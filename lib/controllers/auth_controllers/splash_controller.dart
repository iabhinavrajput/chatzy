import 'dart:convert';
import 'dart:developer';
import 'package:firebase_remote_config/firebase_remote_config.dart';
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import '../../config.dart';
import '../../models/usage_control_model.dart';
import '../../models/user_setting_model.dart';
import '../common_controllers/contact_controller.dart';
import '../recent_chat_controller.dart';

class SplashController extends GetxController {
  SharedPreferences? pref;
  DocumentSnapshot<Map<String, dynamic>>? rmk, uck;

  @override
  void onReady() async {
    await getAdminPermission();

    var user = appCtrl.storage.read(session.user);
    appCtrl.user = user;
    appCtrl.pref = pref;
    log("user :$user");

    bool permission = appCtrl.storage.read(session.contactPermission) ?? false;
    log("permission :$permission");
    if (permission) {
      if (user != null) {
        final ContactProvider contactProvider =
        Provider.of<ContactProvider>(Get.context!, listen: false);
        bool isContact = await contactProvider.checkForLocalSaveOrNot();
        log("isContact ;$isContact");
        if (isContact) {
          contactProvider.loadContactsFromLocal();
        } else {
          contactProvider.fetchContacts(
            appCtrl.user["phone"],
          );
        }
        /* final FetchContactController registerAvailableContact =
            Provider.of<FetchContactController>(Get.context!, listen: false);
        registerAvailableContact.fetchContacts(
            Get.context!, appCtrl.user["phone"], pref ?? appCtrl.pref!, true);*/
      }
    }
    bool isOnBoard = appCtrl.storage.read('onBoard') ?? false;
    // bool isInvite = appCtrl.storage.read('skip') ?? false;
    appCtrl.update();
    update();
    final RecentChatController recentChatController =
    Provider.of<RecentChatController>(Get.context!, listen: false);

    if (user != null) {
      recentChatController.checkChatList(pref!);
    }

    appCtrl.update();
    Get.forceAppUpdate();
    dynamic lan;
    try {
      await FirebaseFirestore.instance
          .collection(collectionName.languages)
          .doc(collectionName.defaultLanguage)
          .get()
          .then((value) {
        if (value.exists) {
          lan = value.data()!["language"];
        }
      });
    } catch (e) {
      debugPrint("Error fetching language data: $e");
      // Continue with default language if Firebase is unavailable
      lan = {"language": {"code": "en_US"}};
    }
    update();
    bool isBiometric = appCtrl.storage.read(session.isBiometric) ?? false;
    appCtrl.isBiometric = isBiometric;
    fetchDataFromRemoteConfig();
/*
    PermissionStatus status = await Permission.notification.request();
    if (status.isGranted) {
      debugPrint("CHECK NOT PERMISSION");
    } else {
      Permission.notification.request();
      update();
    }
*/

    /*try {
      int count = 0;
      await FirebaseFirestore.instance
          .collection(collectionName.users)
          .get()
          .then(
        (value) async {
          log("value.docs. :${value.docs.length}");
          if (value.docs.isNotEmpty) {
            for (var d in value.docs) {
              // count++;
              await FirebaseFirestore.instance
                  .collection(collectionName.calls)
                  .doc(d.id)
                  .delete();
              log("COUNT :${value.docs}");
              await FirebaseFirestore.instance
                  .collection(collectionName.users)
                  .doc(d.id)
                  .delete();
              log("COUNT :${d.id}");
            }
          } else {
            log("ERROR WHILE DELETE");
          }
        },
      ).onError(
        (error, stackTrace) {
          log("WWWWW : $error");
        },
      );

      await FirebaseFirestore.instance
          .collection(collectionName.groups)
          .get()
          .then(
        (value) async {
          log("vGROUPalue.docs. :${value.docs.length}");
          if (value.docs.isNotEmpty) {
            for (var d in value.docs) {
              await FirebaseFirestore.instance
                  .collection(collectionName.groups)
                  .doc(d.id)
                  .delete();
            }
          } else {
            log("ERROR WHILE DELETE");
          }
        },
      ).onError(
        (error, stackTrace) {
          log("WWWWW : $error");
        },
      );
    } on FirebaseException catch (e) {
      log("ERROR : $e");
    }*/

    Future.delayed(const Duration(milliseconds: 2300), () async {
      if (isOnBoard) {
        if (user == "" || user == null) {
          Get.offAllNamed(routeName.loginScreen, arguments: pref);
        } else {
          if (user['email'] == null || user['name'] == "") {
            Get.offAllNamed(routeName.loginScreen, arguments: pref);
          } else {
            if (isBiometric == true) {
              LocalAuthentication auth = LocalAuthentication();
              bool authenticated = false;
              try {
                authenticated = await auth.authenticate(
                    localizedReason: "Scan your finger to authenticate",
                    options: const AuthenticationOptions(
                        useErrorDialogs: true,
                        stickyAuth: true,
                        biometricOnly: true));
                log("message:::${appFonts.deviceNotSupported.tr}");
                Get.offAllNamed(routeName.dashboard, arguments: pref);
                return authenticated;
              } on PlatformException {
                log("message:::${appFonts.deviceNotSupported.tr}");
                flutterAlertMessage(msg: appFonts.deviceNotSupported.tr);
                return false;
              }
              /*   bool isAuth = await msgCtrl.authenticate();
              if (isAuth) {
                Get.toNamed(routeName.fingerScannerScreen, arguments: pref);
              } else {
                snackBar("Failed to Authenticate");
              } */
              /*    Get.toNamed(routeName.fingerScannerScreen, arguments: pref); */
            } else {
              log("-=-=-=-=-=-=-=-=-=${appCtrl.storage.read(session.locale)}', '${appCtrl.storage.read(session.countryCode)}");
              Get.offAllNamed(routeName.dashboard, arguments: pref);
            }
          }
        }
      } else {
        Get.offAllNamed(routeName.onBoardingScreen, arguments: pref);
      }
      update();
    });

    String lanCode = 'en'; // Default language code
    try {
      lanCode = lan["code"].toString().split("_")[0];
      String countryCode = lan["code"].toString().split("_")[1];
      Locale? locale = Locale(lanCode, countryCode);
       Get.updateLocale(locale);
    } catch (e) {
      log("Error processing language code: $e");
    }

    //language
    var language = await appCtrl.storage.read(session.locale) ?? lanCode;
    debugPrint("LANGUAGE1 $language");
    appCtrl.languageVal = language;
    Get.updateLocale(Locale('${appCtrl.storage.read(session.locale)}',
        '${appCtrl.storage.read(session.countryCode)}') /*  locale */);
    appCtrl.locale = Locale('${appCtrl.storage.read(session.locale)}',
        '${appCtrl.storage.read(session.countryCode)}') /*  locale */;
    log("message12121212====> ${appCtrl.locale}");
    Get.updateLocale(Locale('${appCtrl.storage.read(session.locale)}',
        '${appCtrl.storage.read(session.countryCode)}') /*  locale */);
    update();
    bool isRtlSave = appCtrl.storage.read(session.isRTL) ?? false;
    bool isThemeSave = appCtrl.storage.read(session.isDarkMode) ?? false;
    appCtrl.isRTL = isRtlSave;
    ThemeService().switchTheme(isThemeSave);
    appCtrl.isTheme = isThemeSave;

    try {
      final agoraToken = await FirebaseFirestore.instance
          .collection(collectionName.config)
          .doc(collectionName.agoraToken)
          .get();
      await appCtrl.storage.write(session.agoraToken, agoraToken.data());
    } catch (e) {
      debugPrint("Error fetching agora token in onReady: $e");
      // Continue without agora token if Firebase is unavailable
    }

    try {
      firebaseCtrl.statusDeleteAfter24Hours();
      firebaseCtrl.deleteForAllUsers();
    } catch (e) {
      debugPrint("Error in firebaseCtrl methods: $e");
      // Continue if these methods fail
    }
    // TODO: implement onReady
    super.onReady();
  }

  getAdminPermission() async {
    final usageControls = rmk;
    if (usageControls != null && usageControls.data() != null) {
      debugPrint("dfddddddd${usageControls.data()}");
      appCtrl.usageControlsVal =
          UsageControlModel.fromJson(usageControls.data()!);
      appCtrl.storage.write(session.usageControls, usageControls.data());
    } else {
      // Use default values when usageControls is null
      appCtrl.usageControlsVal = UsageControlModel.fromJson({});
    }

    final userAppSettings = uck;
    if (userAppSettings != null && userAppSettings.data() != null) {
      log("admin 4: ${userAppSettings.data()}");
      appCtrl.userAppSettingsVal =
          UserAppSettingModel.fromJson(userAppSettings.data()!);
    } else {
      // Use default values when userAppSettings is null
      appCtrl.userAppSettingsVal = UserAppSettingModel.fromJson({});
    }
    
    try {
      final agoraToken = await FirebaseFirestore.instance
          .collection(collectionName.config)
          .doc(collectionName.agoraToken)
          .get();
      await appCtrl.storage.write(session.agoraToken, agoraToken.data());
    } catch (e) {
      debugPrint("Error fetching agora token: $e");
      // Continue without agora token if Firebase is unavailable
    }

    update();
    appCtrl.update();
    Get.forceAppUpdate();
  }

  fetchDataFromRemoteConfig() async {
    try {
      final remoteConfig = FirebaseRemoteConfig.instance;
      // Configure settings for remote config fetch
      await remoteConfig.setConfigSettings(RemoteConfigSettings(
          fetchTimeout: const Duration(minutes: 1),
          minimumFetchInterval: const Duration(minutes: 5)));

      update();
      // Fetch and activate remote config data
      await remoteConfig.fetchAndActivate();
      String defaultRegulationsHelpURL =
      remoteConfig.getString('notification_url');
      appCtrl.notificationUrl = defaultRegulationsHelpURL;

      dynamic mapValues =
      json.decode(remoteConfig.getValue("firebase_credentials").asString());
      appCtrl.firebaseCred = mapValues;
      log("appCtrl.firebaseCred :${appCtrl.firebaseCred}");
      appCtrl.update();
    } catch (e) {
      debugPrint("Error fetching remote config: $e");
      // Continue with default values if Firebase Remote Config is unavailable
    }
  }
}
