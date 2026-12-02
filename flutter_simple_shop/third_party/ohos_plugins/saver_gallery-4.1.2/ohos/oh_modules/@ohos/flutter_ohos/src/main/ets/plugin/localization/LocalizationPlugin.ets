/*
* Copyright (c) 2023 Hunan OpenValley Digital Industry Development Co., Ltd. All rights reserved.
* Use of this source code is governed by a BSD-style license that can be
* found in the LICENSE_KHZG file.
*
* Based on LocalizationPlugin.java originally written by
* Copyright (C) 2013 The Flutter Authors.
*
*/

import LocalizationChannel, {
  LocalizationMessageHandler
} from '../../embedding/engine/systemchannels/LocalizationChannel'
import common from '@ohos.app.ability.common';
import intl from '@ohos.intl';
import Log from '../../util/Log';
import i18n from '@ohos.i18n';

const TAG = "LocalizationPlugin";

export default class LocalizationPlugin {
  private localizationChannel: LocalizationChannel;
  private context: common.Context;

  localeFromString(localeString: string): intl.Locale {
    localeString = localeString.replace('_', '-');
    let parts: string[] = localeString.split('-', -1);
    let languageCode = parts[0];
    let scriptCode = "";
    let countryCode = "";
    let index: number = 1;

    if (parts.length > index && parts[index].length == 4) {
      scriptCode = parts[index];
      index++;
    }

    if (parts.length > index && parts[index].length >= 2 && parts[index].length <= 3) {
      countryCode = parts[index];
      index++;
    }
    return new intl.Locale(languageCode + '-' + countryCode + '-' + scriptCode);
  }

  private localizationMessageHandler: LocalizationMessageHandler =
    new enterGetStringResource((key: string, localeString: string | null) => {

      Log.i(TAG, "getStringResource,key: " + key + ",localeString: " + localeString);
      let localContext: common.Context = this.context;
      let stringToReturn: string | null = null;
      // 获取资源管理器
      let resMgr = localContext.resourceManager;

      try {
        // 如果localeString不为空，则更新为指定地区的资源管理器
        if (localeString) {
          let overrideConfig = resMgr.getOverrideConfiguration();
          overrideConfig.locale = localeString;
          let overrideResMgr = resMgr.getOverrideResourceManager(overrideConfig);
          stringToReturn = overrideResMgr.getStringByNameSync(key);
        } else {
          stringToReturn = resMgr.getStringByNameSync(key);
        }
      } catch (e) {
        Log.e(TAG, e);
        return null;
      }

      return stringToReturn;
    })

  constructor(context: common.Context, localizationChannel: LocalizationChannel) {
    this.context = context;
    this.localizationChannel = localizationChannel;
    this.localizationChannel.setLocalizationMessageHandler(this.localizationMessageHandler);
  }

  /**
   * Sends the preferred language list to Flutter.
   * A language that already has a region keeps it. A language without a region
   * gets the current system region, matching the list iOS puts in preferredLanguages.
   */
  sendLocaleToFlutter(): void {
    let languages: Array<string> = i18n.System.getPreferredLanguageList();
    let systemRegion: string = i18n.System.getSystemRegion();
    let data: Array<string> = [];
    for (let i = 0; i < languages.length; i++) {
      data.push(this.languageIdWithRegion(languages[i], systemRegion));
    }
    this.localizationChannel.sendLocales(data);
  }

  /**
   * Returns the language id unchanged when it already has a region.
   * Otherwise appends systemRegion, keeping the script when one is present.
   * Not private so unit tests can call each synthesis branch directly.
   */
  languageIdWithRegion(languageId: string, systemRegion: string): string {
    let locale: intl.Locale = new intl.Locale(languageId);
    if (systemRegion.length === 0 || locale.language.length === 0 || locale.region.length > 0) {
      return languageId;
    }
    if (locale.script.length > 0) {
      return locale.language + '-' + locale.script + '-' + systemRegion;
    }
    return locale.language + '-' + systemRegion;
  }
}

class enterGetStringResource {
  getStringResource: (key: string, localeString: string | null) => string | null

  constructor(getStringResource: (key: string, localeString: string | null) => string | null) {
    this.getStringResource = getStringResource
  }
}
