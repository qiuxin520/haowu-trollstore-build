/*
* Copyright (c) 2023 Hunan OpenValley Digital Industry Development Co., Ltd. All rights reserved.
* Use of this source code is governed by a BSD-style license that can be
* found in the LICENSE_KHZG file.
*
* Based on PlatformViewsController.java originally written by
* Copyright (C) 2013 The Flutter Authors.
*
*/

import PlatformViewsChannel, {
  PlatformViewBufferResized,
  PlatformViewCreationRequest,
  PlatformViewResizeRequest,
  PlatformViewsHandler,
  PlatformViewTouch,
  PlatformViewBufferSize
} from '../../../ets/embedding/engine/systemchannels/PlatformViewsChannel';
import PlatformView, { Params } from './PlatformView';
import { DVModel, DVModelChildren, DVModelEvents, DVModelParameters, } from '../../view/DynamicView/dynamicView';
import { createDVModelFromJson } from '../../view/DynamicView/dynamicViewJson';
import display from '@ohos.display';
import { TextureRegistry } from '../../view/TextureRegistry';
import TextInputPlugin from '../editing/TextInputPlugin';
import { PlatformViewWrapper } from './PlatformViewWrapper';
import { FlutterOverlaySurface } from '../../embedding/engine/FlutterOverlaySurface';
import HashSet from '@ohos.util.HashSet';
import PlatformViewRegistry from './PlatformViewRegistry';
import PlatformViewRegistryImpl from './PlatformViewRegistryImpl';
import DartExecutor from '../../embedding/engine/dart/DartExecutor';
import { FlutterMutatorView } from '../../embedding/engine/mutatorsstack/FlutterMutatorView';
import Log from '../../util/Log'
import PlatformViewFactory from './PlatformViewFactory'
import { ByteBuffer } from '../../util/ByteBuffer';
import Any from '../common/Any';
import { ArrayList, Stack } from '@kit.ArkTS';
import { CustomTouchEvent, CustomTouchObject } from './CustomTouchEvent';
import { NodeRenderType } from '@kit.ArkUI';
import { PlatformViewInfo } from '../../embedding/ohos/PlatformViewInfo';
import { EmbeddingNodeController } from '../../embedding/ohos/EmbeddingNodeController';
import TouchEventProcessor from '../../embedding/ohos/TouchEventProcessor';

class DVModelJson {
  compType: string
  children: Array<Any>
  attributes: Any
  events: Any
  build: Any

  constructor(compType: string, children: Array<Any>, attributes: Any, events: Any, build?: Any) {
    this.compType = compType
    this.children = children
    this.attributes = attributes
    this.events = events;
    this.build = build;
  }
}
enum TouchEventType {
  /// Action code for when a primary pointer touched the screen.
  ACTION_DOWN = 0,
  /// Action code for when a primary pointer stopped touching the screen.
  ACTION_UP = 1,
  /// Action code for when the event only includes information about pointer movement.
  ACTION_MOVE = 2,
  /// Action code for when a motion event has been canceled.
  ACTION_CANCEL = 3,
  /// Action code for when a secondary pointer touched the screen.
  ACTION_POINTER_DOWN = 5,
  /// Action code for when a secondary pointer touched the screen.
  ACTION_POINTER_UP = 6,
}

const TAG = "PlatformViewsController"
const PLATFORM_VIEW_ACTIVE_TOUCHES = 'platformViewActiveTouches';
const PLATFORM_VIEW_LAST_TOUCH_EVENT = 'platformViewLastTouchEvent';
const PLATFORM_VIEW_LAST_TOUCH_EVENT_IS_PX = 'platformViewLastTouchEventIsPx';
const PLATFORM_VIEW_CANCEL_DRAINING = 'platformViewCancelDraining';

export default class PlatformViewsController implements PlatformViewsHandler {
  private registry: PlatformViewRegistryImpl;
  private context: Context | null = null;
  private textureRegistry: TextureRegistry | null = null;
  private textInputPlugin: TextInputPlugin | null = null;
  private platformViewsChannel: PlatformViewsChannel | null = null;
  private nextOverlayLayerId: number = 0;
  private focusViewId: number = -1;
  private viewIdWithTextureId: Map<number, number>;
  private viewIdWithNodeController: Map<number, EmbeddingNodeController>;
  private viewWrappers: Map<number, PlatformViewWrapper>;
  private currentFrameUsedOverlayLayerIds: HashSet<number>;
  private currentFrameUsedPlatformViewIds: HashSet<number>;
  private rootDVModel: DVModel =
    new DVModel("Stack", new DVModelParameters(), new DVModelEvents(), new DVModelChildren(), null);

  constructor() {
    this.registry = new PlatformViewRegistryImpl();
    this.currentFrameUsedOverlayLayerIds = new HashSet();
    this.currentFrameUsedPlatformViewIds = new HashSet();
    this.viewWrappers = new Map();
    this.viewIdWithTextureId = new Map();
    this.viewIdWithNodeController = new Map();
  }

  createForPlatformViewLayer(request: PlatformViewCreationRequest): void {
    Log.i(TAG, "Enter createForPlatformViewLayer");
    this.ensureValidRequest(request);

    let platformView: PlatformView = this.createPlatformView(request);

    this.configureForHybridComposition(platformView, request);
  }

  private isTerminalTouch(type: TouchType): boolean {
    return type === TouchType.Up || type === TouchType.Cancel;
  }

  private cloneTouchObjectWithType(touch: CustomTouchObject, type: TouchType): CustomTouchObject {
    return new CustomTouchObject(type, touch.id, touch.displayX, touch.displayY, touch.windowX, touch.windowY,
      touch.screenX, touch.screenY, touch.x, touch.y);
  }

  private getActiveTouches(params: Record<string, Any>, create: boolean = false): Map<number, CustomTouchObject> | undefined {
    let activeTouches = params[PLATFORM_VIEW_ACTIVE_TOUCHES] as Map<number, CustomTouchObject> | undefined;
    if (activeTouches === undefined && create) {
      activeTouches = new Map<number, CustomTouchObject>();
      params[PLATFORM_VIEW_ACTIVE_TOUCHES] = activeTouches;
    }
    return activeTouches;
  }

  private rememberPostedTouchEvent(params: Record<string, Any>, event: CustomTouchEvent, isPx: boolean = true): void {
    params[PLATFORM_VIEW_LAST_TOUCH_EVENT] = event;
    params[PLATFORM_VIEW_LAST_TOUCH_EVENT_IS_PX] = isPx;

    let activeTouches = this.getActiveTouches(params, true)!;
    if (event.type === TouchType.Cancel) {
      activeTouches.clear();
      return;
    }

    for (let touch of event.changedTouches) {
      if (this.isTerminalTouch(touch.type)) {
        activeTouches.delete(touch.id);
      } else {
        activeTouches.set(touch.id, this.cloneTouchObjectWithType(touch, touch.type));
      }
    }

    for (let touch of event.touches) {
      if (this.isTerminalTouch(touch.type)) {
        activeTouches.delete(touch.id);
      } else {
        activeTouches.set(touch.id, this.cloneTouchObjectWithType(touch, touch.type));
      }
    }
  }

  private clearTrackedTouchState(params: Record<string, Any>): void {
    params['down'] = false;
    params['touchEvent'] = undefined;
    params['mouseEvent'] = undefined;
    params['mouseDownSynthesized'] = false;
    params[PLATFORM_VIEW_LAST_TOUCH_EVENT] = undefined;
    params[PLATFORM_VIEW_LAST_TOUCH_EVENT_IS_PX] = undefined;
    const activeTouches = this.getActiveTouches(params);
    activeTouches?.clear();
    params[PLATFORM_VIEW_ACTIVE_TOUCHES] = undefined;
  }

  private postTouchCancelEvent(nodeController: EmbeddingNodeController,
    lastTouchEvent: CustomTouchEvent | undefined,
    lastTouchEventIsPx: boolean,
    viewId: number,
    reason: string,
    source: string,
    cancelTouches: Array<CustomTouchObject>): boolean {
    const cancelEvent = new CustomTouchEvent(TouchType.Cancel, cancelTouches, cancelTouches,
      Date.now(),
      lastTouchEvent?.source ?? SourceType.TouchScreen, lastTouchEvent?.pressure ?? 1,
      lastTouchEvent?.tiltX ?? 0, lastTouchEvent?.tiltY ?? 0, lastTouchEvent?.sourceTool ?? SourceTool.Finger);
    let ret = false;
    try {
      ret = nodeController.postEvent(cancelEvent, lastTouchEventIsPx);
    } catch (err) {
      Log.e(TAG, "Sending platform view touch cancel threw an exception", err);
    }
    Log.i(TAG, "platform_view_touch_cancel sent viewId=" + viewId
      + " reason=" + reason + " source=" + source + " changedTouches=" + cancelTouches.length
      + " ret=" + ret);
    return ret;
  }

  private cancelActiveTouchIfNeeded(viewId: number, params: Record<string, Any>, reason: string): void {
    const nodeController = params['nodeController'] as EmbeddingNodeController | undefined;
    const activeTouches = this.getActiveTouches(params);
    const lastTouchEvent = params[PLATFORM_VIEW_LAST_TOUCH_EVENT] as CustomTouchEvent | undefined;
    const lastTouchEventIsPx = params[PLATFORM_VIEW_LAST_TOUCH_EVENT_IS_PX] as boolean ?? false;
    const pendingTouchEvents = params['touchEvent'] as Array<CustomTouchEvent> | undefined;
    const pendingCount = pendingTouchEvents === undefined ? 0 : pendingTouchEvents.length;

    if (nodeController === undefined) {
      Log.i(TAG, "platform_view_touch_cancel skip viewId=" + viewId
        + " reason=" + reason + " no_node pending=" + pendingCount);
      this.clearTrackedTouchState(params);
      return;
    }

    let cancelTouches: Array<CustomTouchObject> = [];
    let cancelSource: string = "none";
    if (activeTouches !== undefined && activeTouches.size > 0) {
      activeTouches.forEach((touch: CustomTouchObject) => {
        cancelTouches.push(this.cloneTouchObjectWithType(touch, TouchType.Cancel));
      });
      cancelSource = "active_map";
    } else if (lastTouchEvent !== undefined) {
      const sourceTouches = lastTouchEvent.touches.length > 0 ? lastTouchEvent.touches : lastTouchEvent.changedTouches;
      for (let touch of sourceTouches) {
        cancelTouches.push(this.cloneTouchObjectWithType(touch, TouchType.Cancel));
      }
      cancelSource = "last_event";
    }

    if (cancelTouches.length > 0) {
      if (cancelTouches.length > 1) {
        for (let i = 0; i < cancelTouches.length; i++) {
          this.postTouchCancelEvent(nodeController, lastTouchEvent, lastTouchEventIsPx,
            viewId, reason, cancelSource + "_single_" + i, [cancelTouches[i]]);
        }
      }
      this.postTouchCancelEvent(nodeController, lastTouchEvent, lastTouchEventIsPx,
        viewId, reason, cancelSource + "_combined", cancelTouches);
      params[PLATFORM_VIEW_CANCEL_DRAINING] = true;
    } else {
      Log.i(TAG, "platform_view_touch_cancel skip viewId=" + viewId
        + " reason=" + reason + " no_touch pending=" + pendingCount);
    }

    this.clearTrackedTouchState(params);
  }

  dispose(viewId: number): void {
    let viewWrapper = this.viewWrappers.get(viewId);
    if (viewWrapper == null) {
      Log.e(TAG, "Disposing unknown platform view with id: " + viewId);
      return;
    }
    let disposedParams = viewWrapper.getDvModel().getLayoutParams() as Record<string, Any>;
    this.cancelActiveTouchIfNeeded(viewId, disposedParams, "dispose");

    if (this.focusViewId == viewId) {
      this.clearFocus(viewId);
      this.focusViewId = -1;
    }
    this.viewWrappers.delete(viewId);
    let textureId = this.viewIdWithTextureId.get(viewId);

    if (textureId != undefined) {
      this.textureRegistry!.unregisterTexture(textureId);
    }
    this.viewIdWithTextureId.delete(viewId);

    this.viewIdWithNodeController.get(viewId)?.disposeFrameNode()
    this.viewIdWithNodeController.delete(viewId);

    if (viewWrapper != null) {
      let index = this.rootDVModel.children.indexOf(viewWrapper.getDvModel());

      if (index > -1) {
        this.rootDVModel.children.splice(index, 1);
        viewWrapper.getView().onFlutterViewDetached();
      }
    }

    try {
      viewWrapper.getView().dispose();
    } catch (err) {
      Log.e(TAG, "Disposing platform view threw an exception", err);
    }
  }

  setParams: (params: DVModelParameters, key: string, element: Any) => void =
    (params: DVModelParameters, key: string, element: Any): void => {
      let params2 = params as Record<string, Any>;
      params2[key] = element;
    }

  getParams: (params: DVModelParameters, key: string) => number = (params: DVModelParameters, key: string): number => {
    let params2 = params as Record<string, Any>;
    return params2[key];
  }

  resize(request: PlatformViewResizeRequest, onComplete: PlatformViewBufferResized): void {
    let physicalWidth: number = this.toPhysicalPixels(request.newLogicalWidth);
    let physicalHeight: number = this.toPhysicalPixels(request.newLogicalHeight);
    let viewId: number = request.viewId;
    Log.i(TAG,
      `Resize viewId ${viewId}, pw:${physicalWidth}, ph:${physicalHeight},lw:${request.newLogicalWidth}, lh:${request.newLogicalHeight}`);

    let viewWrapper = this.viewWrappers.get(request.viewId)
    let params: DVModelParameters | undefined = viewWrapper?.getDvModel()!.params

    this.setParams(params!, "width", physicalWidth);
    this.setParams(params!, "height", physicalHeight);

    let textureId = this.viewIdWithTextureId.get(viewId);
    if (textureId != undefined) {
      let density = this.getDisplayDensity();
      this.textureRegistry?.notifyTextureResizing(textureId, request.newLogicalWidth * density, request.newLogicalHeight * density);
    }

    onComplete.run(new PlatformViewBufferSize(physicalWidth, physicalHeight));
  }

  /**
   * Updates the offset position of a platform view.
   * @param viewId - The ID of the platform view
   * @param top - The top offset
   * @param left - The left offset
   */
  offset(viewId: number, top: number, left: number): void {
    Log.i(TAG, `Offset is id${viewId}, t:${top}, l:${left}`);

    let viewWrapper = this.viewWrappers.get(viewId)
    if (viewWrapper === undefined) {
      return;
    }

    let params: DVModelParameters | undefined = viewWrapper?.getDvModel()!.params;
    if (!params) {
      return;
    }
    // When the current value is NaN and the previous value is a normal value,
    // the platformView is considered to have transitioned from visible to invisible.
    // Use Number.isNaN; the page is considered invisible in the background
    // only when both top and left values equal NaN.
    if (Number.isNaN(top) && Number.isNaN(left)) {
      let leftPre: number | undefined = this.getParams(params!, "left");
      let topPre: number | undefined = this.getParams(params!, "top");
      let compType: string | undefined = viewWrapper?.getDvModel().compType;
      if ((leftPre !== undefined && !Number.isNaN(leftPre)) &&
        (topPre !== undefined && !Number.isNaN(topPre)) &&
        (compType === "NodeContainer")) {
        const nodeController = (params as Record<string, EmbeddingNodeController>)?.nodeController;
        if (nodeController instanceof EmbeddingNodeController) {
          nodeController.notifyPlatformViewInvisible();
        }
      }
      // Preserve NaN in left/top so the invisible state is detectable on
      // subsequent frames.  Also drop the touch correction here; transform()
      // re-checks the NaN marker before applying a transform, so an affine
      // arriving for an invisible view cannot overwrite the marker either.
      let paramsRecord = params! as Record<string, Any>;
      paramsRecord['affineTransform'] = undefined;
      this.setParams(params!, "left", left);
      this.setParams(params!, "top", top);
      return;
    }

    this.setParams(params!, "left", left);
    this.setParams(params!, "top", top);
  }

  /**
   * Handles the standalone 'transform' platform message: the framework sends
   * the local→global affine separately from 'offset', straight from the
   * framework's render object, so rotation support can be added without
   * changing the setOffset override signature that downstream packages
   * implement and mock.
   *
   * Positioning is derived entirely from the affine (its translation part
   * equals the most recently stored offset), applying the same rotation
   * positioning + touch-correction derivation as before.
   *
   * @param viewId - The ID of the platform view
   * @param transform - Optional local→global affine [scaleX, shearY, shearX, scaleY, translateX, translateY];
   *                    undefined/null (or shorter than 6) clears rotation positioning and touch correction
   */
  transform(viewId: number, transform?: Array<number>): void {
    Log.i(TAG, `Transform is id${viewId}, t:${transform}`);

    let viewWrapper = this.viewWrappers.get(viewId)
    if (viewWrapper === undefined) {
      return;
    }

    let params: DVModelParameters | undefined = viewWrapper?.getDvModel()!.params;
    if (!params) {
      return;
    }

    let paramsRecord = params as Record<string, Any>;
    if (transform !== undefined && transform.length >= 6) {
      // The offset side may have just marked this view invisible by storing
      // NaN in left/top.  Never overwrite that NaN marker (it drives
      // visibility detection on later frames); just drop the touch
      // correction, same as the NaN branch of offset().
      let left: number | undefined = this.getParams(params, "left");
      let top: number | undefined = this.getParams(params, "top");
      if (left !== undefined && Number.isNaN(left) && top !== undefined && Number.isNaN(top)) {
        paramsRecord['affineTransform'] = undefined;
        return;
      }
      // applyTransformOffset repositions the native node from the affine
      // alone (its translation part equals the offset just sent).
      this.applyTransformOffset(params, transform);
    } else {
      // null / too-short affine: clear rotation positioning and touch
      // correction; positioning falls back to the last plain 'offset' values.
      paramsRecord['affineTransform'] = undefined;
    }
  }

  /**
   * Applies the local→global affine to position the platform view and derives
   * the global→local affine used to correct touch coordinates.
   *
   * transform = [scaleX, shearY, shearX, scaleY, translateX, translateY] with
   * gx = scaleX*lx + shearY*ly + translateX, gy = shearX*lx + scaleY*ly + translateY.
   *
   * The native node is positioned at the visual top-left of the rotated
   * bounding box, computed as the min of the four transformed corners. This is
   * correct for any rotation/scale and is independent of the view's on-screen
   * position (unlike a screen-edge heuristic). The inverse (global→local) is
   * stored as params['affineTransform'] = [invScaleX, invShearY, invTx, invShearX, invScaleY, invTy]
   * and applied to touch events in TouchEventProcessor.postTouchEvent / .applyAffineTransform.
   *
   * @param params - The layout parameters to update
   * @param transform - The local→global affine [scaleX, shearY, shearX, scaleY, translateX, translateY]
   */
  private applyTransformOffset(params: DVModelParameters, transform: Array<number>): void {
    // Local→global affine: gx = scaleX·lx + shearY·ly + translateX , gy = shearX·lx + scaleY·ly + translateY
    let scaleX     = transform[0];
    let shearY     = transform[1];
    let shearX     = transform[2];
    let scaleY     = transform[3];
    let translateX = transform[4];
    let translateY = transform[5];

    // Guard against non-finite coefficients (NaN / Infinity) from the Dart
    // side.  If any component is non-finite, the determinant check below
    // would be bypassed (Math.abs(NaN) < 1e-9 === false), and every
    // subsequent division would produce NaN, poisoning the touch transform.
    // Clear affineTransform and fall back to the plain-offset path.
    if (!Number.isFinite(scaleX) || !Number.isFinite(shearY) || !Number.isFinite(shearX) ||
        !Number.isFinite(scaleY) || !Number.isFinite(translateX) || !Number.isFinite(translateY)) {
      let paramsRecord = params as Record<string, Any>;
      paramsRecord['affineTransform'] = undefined;
      // With non-finite input the translation is unusable too; keep the
      // current position rather than writing NaN.  (Purely defensive: the
      // Dart side sends a clearing null for such matrices.)
      return;
    }

    // Check for a degenerate (singular) 2×2 part early.  When the determinant
    // is near zero the four transformed corners collapse to a line/point, so
    // the 4-corner min would not produce a meaningful "visual top-left" and
    // the inverse does not exist.  Fall back to the translation component
    // (translateX, translateY) for positioning and clear the touch transform.
    let det = scaleX * scaleY - shearY * shearX;
    if (Math.abs(det) < 1e-9) {
      let paramsRecord = params as Record<string, Any>;
      paramsRecord['affineTransform'] = undefined;
      // Degenerate affine: position by the affine's own translation (the
      // plain offset), NOT the caller-provided left/top — those may still be
      // the previous frame's rotated bounding box corner because the plain
      // 'offset' message can be de-duped away by the framework.
      this.setParams(params, "left", translateX);
      this.setParams(params, "top", translateY);
      return;
    }

    // params width/height are in logical pixels (vp).  Despite the name,
    // toPhysicalPixels is effectively an identity function:
    //   Math.round(px2vp(logical * density)) = Math.round(logical)
    // so the stored values are already in the same unit as the transform
    // matrix (logical).  Do NOT divide by density again.
    let viewWidth = this.getParams(params, "width");
    let viewHeight = this.getParams(params, "height");
    let posLeft: number;
    let posTop: number;
    if (!Number.isNaN(viewWidth) && !Number.isNaN(viewHeight) && viewWidth > 0 && viewHeight > 0) {
      // Visual top-left = min over the 4 corners (0,0),(viewWidth,0),(0,viewHeight),(viewWidth,viewHeight).
      posLeft = translateX + Math.min(0, Math.min(scaleX * viewWidth, Math.min(shearY * viewHeight, scaleX * viewWidth + shearY * viewHeight)));
      posTop = translateY + Math.min(0, Math.min(shearX * viewWidth, Math.min(scaleY * viewHeight, shearX * viewWidth + scaleY * viewHeight)));
    } else {
      // Dimensions not yet known: fall back to the origin corner's position.
      posLeft = translateX;
      posTop = translateY;
    }
    this.setParams(params, "left", posLeft);
    this.setParams(params, "top", posTop);

    // Derive the global→local affine (inverse of the 2x2 rotation/scale part).
    // localX = invScaleX·gx + invShearY·gy + invTx ; localY = invShearX·gx + invScaleY·gy + invTy
    let paramsRecord = params as Record<string, Any>;
    let invScaleX = scaleY / det;
    let invShearY = -shearY / det;
    let invTx = (shearY * translateY - scaleY * translateX) / det;
    let invShearX = -shearX / det;
    let invScaleY = scaleX / det;
    let invTy = (shearX * translateX - scaleX * translateY) / det;
    let affineTransform: Array<number> = [invScaleX, invShearY, invTx, invShearX, invScaleY, invTy];
    paramsRecord['affineTransform'] = affineTransform;
  }

  hover(viewId: number) {
    for (let key of this.viewWrappers.keys()) {
      let viewWrapper: undefined | PlatformViewWrapper = this.viewWrappers.get(key);
      let dvModel = viewWrapper?.getDvModel();
      let params = dvModel?.getLayoutParams() as Record<string, Any>;
      if (key == viewId) {
        params["hover"] = true;
      } else {
        params["hover"] = false;
      }
    }
  }

  onTouch(touch: PlatformViewTouch): void {
    let viewWrapper: undefined | PlatformViewWrapper = this.viewWrappers.get(touch.viewId)
    this.focusViewId = touch.viewId;
    if (viewWrapper != undefined) {
      let dvModel = viewWrapper.getDvModel()
      let params = dvModel.getLayoutParams() as Record<string, Any>;
      //接收到点击类型为down的时候
      if (touch.action === TouchEventType.ACTION_DOWN) {
        //将当前点击状态设置为true
        params['down'] = true
        params[PLATFORM_VIEW_CANCEL_DRAINING] = false;
        //首次收到触控点击类型为 OH_NATIVEXCOMPONENT_DOWN ，则将存到列表中的事件分发出去
        let touchEventArray: Array<CustomTouchEvent> | undefined = params['touchEvent'] as Array<CustomTouchEvent>
        if (touchEventArray !== undefined) {
          let nodeController = params['nodeController'] as EmbeddingNodeController;
          let affineTransform = params['affineTransform'] as Array<number> | undefined;
          for (let it of touchEventArray) {
            // Correct local coordinates for rotation/scale using the global→local
            // affine stored at layout time (PlatformViewsController.offset).
            TouchEventProcessor.applyAffineTransform(it, affineTransform);
            nodeController.postEvent(it)
            this.rememberPostedTouchEvent(params, it);
          }
          //首次执行完之后，将列表数据置空
          params['touchEvent'] = undefined
        }

        //首次收到鼠标点击类型为 OH_NATIVEXCOMPONENT_MOUSE_PRESS ，则将存到列表中的事件分发出去
        let mouseEventArray: Array<MouseEvent> | undefined = params['mouseEvent'] as Array<MouseEvent>
        if (mouseEventArray !== undefined) {
          let nodeController = params['nodeController'] as EmbeddingNodeController;
          for (let it of mouseEventArray) {
            nodeController.postMouseEvent(it)
          }
          //首次执行完之后，将列表数据置空
          params['mouseEvent'] = undefined
        }
        //当前接收的事件类型为up的时候
      } else if (touch.action === TouchEventType.ACTION_UP || touch.action === TouchEventType.ACTION_CANCEL) {
        if (touch.action === TouchEventType.ACTION_CANCEL) {
          this.cancelActiveTouchIfNeeded(touch.viewId, params, "platform_cancel");
        }
        //手指抬起之后，将当前点击状态设置为false。测试了一下，多个手指突然抬起，最后返回的状态也是ACTION_UP
        //所以，这边就以状态抬起，代表当前用户不点击platformview了
        params['down'] = false
      }
    }
  }

  setDirection(viewId: number, direction: Direction): void {
    let viewWrapper = this.viewWrappers.get(viewId);
    let nodeController = this.viewIdWithNodeController.get(viewId)
    if (nodeController != undefined && viewWrapper != undefined) {
      viewWrapper.setDirection(direction);
      nodeController.setRenderOption(viewWrapper.getView(), viewWrapper.getSurfaceId(),
        NodeRenderType.RENDER_TYPE_TEXTURE, direction);
      let oldBuilderNode = nodeController?.getBuilderNode();
      if(oldBuilderNode != null){
        oldBuilderNode?.getFrameNode()?.getRenderNode()?.dispose();
        oldBuilderNode?.dispose();
      }
      nodeController.rebuild();
    } else {
      Log.w(TAG, "setDirection called for view " + viewId +
        " but platformViewInfo is not available. This may indicate lifecycle management issue.");
    }
  }

  validateDirection(direction: number): boolean {
    return direction == Direction.Ltr || direction == Direction.Rtl || direction == Direction.Auto;
  }

  clearFocus(viewId: number): void {
    const viewWrapper = this.viewWrappers.get(viewId);
    if (viewWrapper == null) {
      Log.e(TAG, "Setting direction to an unknown view with id: " + viewId);
      return;
    }
    const embeddedView = viewWrapper.getView();
    if (embeddedView == null) {
      Log.e(TAG, "Setting direction to a null view with id: " + viewId);
      return;
    }
    // Make the Xcomponent gain focus.
    focusControl.requestFocus("unfocus-xcomponent-node");
  }


  /**
   * Synchronizes the native view hierarchy.
   * @param yes - Whether to synchronize
   * @throws {Error} as this method is not implemented
   */
  synchronizeToNativeViewHierarchy(yes: boolean): void {
    throw new Error('Method not implemented.');
  }


  /**
   * Creates a platform view for texture layer composition mode.
   * @param request - The platform view creation request
   * @returns The texture ID for the created view
   * @throws {Error} if the request is invalid or the view cannot be created
   */
  public createForTextureLayer(request: PlatformViewCreationRequest): number {
    Log.i(TAG, "Enter createForTextureLayer");
    this.ensureValidRequest(request);

    let platformView: PlatformView = this.createPlatformView(request);
    let textureId = this.configureForTextureLayerComposition(platformView, request);
    this.viewIdWithTextureId.set(request.viewId, textureId);
    return textureId;
  }


  /**
   * Ensures that a platform view creation request is valid.
   * @param request - The request to validate
   * @throws {Error} if the request is invalid
   * @private
   */
  private ensureValidRequest(request: PlatformViewCreationRequest): void {
    if (!this.validateDirection(request.direction)) {
      throw new Error("Trying to create a view with unknown direction value: "
        + request.direction
        + "(view id: "
        + request.viewId
        + ")")
    }
  }


  /**
   * Creates a platform view instance from a factory.
   * @param request - The platform view creation request
   * @returns The created PlatformView instance
   * @throws {Error} if the factory is not found or creation fails
   * @private
   */
  private createPlatformView(request: PlatformViewCreationRequest): PlatformView {
    Log.i(TAG, "begin createPlatformView");
    const viewFactory: PlatformViewFactory = this.registry.getFactory(request.viewType);
    if (viewFactory == null) {
      throw new Error("Trying to create a platform view of unregistered type: " + request.viewType)
    }

    let createParams: Any = null;
    if (request.params != null) {
      let byteParas: ByteBuffer = request.params as ByteBuffer;
      createParams = viewFactory.getCreateArgsCodec().decodeMessage(byteParas.buffer);
    }

    if (this.context == null) {
      throw new Error('PlatformView#context is null.');
    }
    let platformView = viewFactory.create(this.context, request.viewId, createParams);

    let embeddedView: WrappedBuilder<[Params]> = platformView.getView();
    if (embeddedView == null) {
      throw new Error("PlatformView#getView() returned null, but an WrappedBuilder reference was expected.");
    }

    return platformView;
  }


  /**
   * Configures the view for Hybrid Composition mode.
   * @param platformView - The platform view to configure
   * @param request - The creation request
   * @private
   */
  private configureForHybridComposition(platformView: PlatformView, request: PlatformViewCreationRequest): void {
    // This path is not implemented yet on OHOS. Keep that behavior explicit so
    // future readers do not assume the texture-path fix also covers hybrid.
    Log.i(TAG, "Using hybrid composition for platform view: " + request.viewId);
  }

  private configureForTextureLayerComposition(platformView: PlatformView,
    request: PlatformViewCreationRequest): number {
    Log.i(TAG, "Hosting view in view hierarchy for platform view: " + request.viewId);
    let viewWrapper: PlatformViewWrapper = new PlatformViewWrapper();
    let surfaceId: string = '0';
    let textureId: number = 0;
    if (this.textureRegistry != null) {
      textureId = this.textureRegistry!.getTextureId();
      surfaceId = this.textureRegistry!.registerTexture(textureId).getSurfaceId().toString();
      Log.i(TAG, "nodeController getSurfaceId: " + surfaceId);
      viewWrapper.setSurfaceId(surfaceId);
    }

    viewWrapper.setView(platformView);
    let physicalWidth: number = this.toPhysicalPixels(request.logicalWidth);
    let physicalHeight: number = this.toPhysicalPixels(request.logicalHeight);

    let nodeController = new EmbeddingNodeController();
    nodeController.setRenderOption(platformView, surfaceId, NodeRenderType.RENDER_TYPE_TEXTURE, request.direction);
    // Persist the native view/surface pair per Flutter viewId so later updates
    // (for example setDirection) always target the correct embedded node.
    viewWrapper.setDirection(request.direction);
    this.viewIdWithNodeController.set(request.viewId, nodeController);
    let dvModel = createDVModelFromJson(new DVModelJson("NodeContainer",
      [],
      {
        "width": physicalWidth,
        "height": physicalHeight,
        "nodeController": nodeController,
        "left": request.logicalLeft,
        "top": request.logicalTop
      },
      {},
      undefined));
    viewWrapper.setDvModel(dvModel);
    this.viewWrappers.set(request.viewId, viewWrapper);

    this.rootDVModel.children.push(viewWrapper.getDvModel());
    platformView.onFlutterViewAttached(this.rootDVModel);
    return textureId;
  }

  getRootDvModel(): DVModel {
    return this.rootDVModel
  }

  public attach(context: Context, textureRegistry: TextureRegistry | null, dartExecutor: DartExecutor): void {
    this.context = context;
    this.textureRegistry = textureRegistry;
    this.platformViewsChannel = new PlatformViewsChannel(dartExecutor);
    this.platformViewsChannel.setPlatformViewsHandler(this);
  }

  public detach(): void {
    if (this.platformViewsChannel != null) {
      this.platformViewsChannel.setPlatformViewsHandler(null);
    }
    this.destroyOverlaySurfaces();
    this.platformViewsChannel = null;
    this.context = null;
    this.textureRegistry = null;
  }

  public detachFromView(): void {
    this.destroyOverlaySurfaces();
    this.removeOverlaySurfaces();
  }

  public attachTextInputPlugin(textInputPlugin: TextInputPlugin): void {
    this.textInputPlugin = textInputPlugin;
  }

  public detachTextInputPlugin(): void {
    this.textInputPlugin = null;
  }

  public getRegistry(): PlatformViewRegistry {
    return this.registry;
  }

  public onDetachedFromNapi(): void {
    this.diposeAllViews();
  }

  public onPreEngineRestart(): void {
    this.diposeAllViews();
  }

  private getDisplayDensity(): number {
    return display.getDefaultDisplaySync().densityPixels;
  }

  private toPhysicalPixels(logicalPixels: number): number {
    return Math.round(px2vp(logicalPixels * this.getDisplayDensity()));
  }

  private toLogicalPixelsByDensity(physicalPixels: number, displayDensity: number): number {
    return Math.round(physicalPixels / displayDensity);
  }

  private toLogicalPixels(physicalPixels: number): number {
    return this.toLogicalPixelsByDensity(physicalPixels, this.getDisplayDensity());
  }

  private diposeAllViews(): void {
    let viewKeys = this.viewWrappers.keys();
    for (let viewId of viewKeys) {
      this.dispose(viewId);
    }
  }

  private initializeRootImageViewIfNeeded(): void {
  }

  public onDisplayOverlaySurface(id: number, x: number, y: number, width: number, height: number): void {
  }

  public onBeginFrame(): void {
    this.currentFrameUsedOverlayLayerIds.clear();
    this.currentFrameUsedPlatformViewIds.clear();
  }

  public onEndFrame(): void {
  }

  private finishFrame(isFrameRenderedUsingImageReaders: boolean): void {
  }

  public createOverlaySurface(): FlutterOverlaySurface {
    return new FlutterOverlaySurface(this.nextOverlayLayerId++);
  }

  private destroyOverlaySurfaces(): void {
  }

  private removeOverlaySurfaces(): void {
  }

  public render(surfaceId: number, platformView: PlatformView,
    width: number, height: number, left: number, top: number) {

    let wrapper = this.viewWrappers.get(surfaceId);
    if (wrapper != null) {
      let params: DVModelParameters | undefined = wrapper?.getDvModel()!.params

      this.setParams(params!, "width", width);
      this.setParams(params!, "height", height);
      this.setParams(params!, "left", left);
      this.setParams(params!, "top", top);
      return;
    }

    let nodeController = new EmbeddingNodeController();

    nodeController.setRenderOption(platformView, surfaceId.toString(), NodeRenderType.RENDER_TYPE_TEXTURE,
      Direction.Auto);

    this.viewIdWithNodeController.set(surfaceId, nodeController);

    let dvModel = createDVModelFromJson(new DVModelJson("NodeContainer",
      [],
      {
        "width": width,
        "height": height,
        "nodeController": nodeController,
        "left": left,
        "top": top
      },
      {},
      undefined));

    let viewWrapper: PlatformViewWrapper = new PlatformViewWrapper();
    viewWrapper.setView(platformView);
    viewWrapper.setSurfaceId(surfaceId.toString());
    viewWrapper.setDvModel(dvModel);
    this.viewWrappers.set(surfaceId, viewWrapper);
    this.rootDVModel.children.push(viewWrapper.getDvModel());
    platformView.onFlutterViewAttached(this.rootDVModel);
  }
}
