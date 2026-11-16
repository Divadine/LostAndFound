import 'dart:async';

import 'package:cached_network_image/cached_network_image.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:lost_and_found/api_providers/api_client.dart';
import 'package:lost_and_found/controllers/auth_controllers.dart';
import 'package:lost_and_found/models/authmodels/profile_screen_model.dart';
import 'package:lost_and_found/repository/Auth_repository.dart';
import 'package:lost_and_found/screens/profile/webView.dart';
import 'package:lost_and_found/shared_widgets/app_bar.dart';
import 'package:lost_and_found/shared_widgets/app_button.dart';
import 'package:lost_and_found/shared_widgets/app_container.dart';
import 'package:lost_and_found/shared_widgets/app_icon_widget.dart';
import 'package:lost_and_found/shared_widgets/app_text.dart';
import 'package:lost_and_found/shared_widgets/no_internet_widget.dart';
import 'package:lost_and_found/utils/app_colors.dart';
import 'package:lost_and_found/utils/app_dialog.dart';
import 'package:lost_and_found/utils/app_images.dart';
import 'package:lost_and_found/utils/app_preferences.dart';
import 'package:lost_and_found/utils/app_permission.dart';
import 'package:lost_and_found/utils/app_routes.dart';
import 'package:lost_and_found/utils/app_ui_helper.dart';
import 'package:lost_and_found/utils/app_urls.dart';
import 'package:lost_and_found/utils/app_utils.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> with WidgetsBindingObserver {

  final authController = AuthControllers(
    authRepository: AuthRepository(
      apiClient: ApiClient(),
    ),
  );
  bool isEnable = false;

  bool _isLoadingProfile = false;

  StreamSubscription<List<ConnectivityResult>>? _connectivitySub;
  bool _isOffline = false;

  ProfileScreenModel? profile;
  Future<void> _loadProfile() async {
    final userId = AppPreferences.getUserId();
    if (userId == null) return;
    final result = await authController.getProfile(userId: userId);
    if (!mounted) return;
    if (result.status == 1 && result.data != null) {
      setState(() => profile = result.data);
    }
  }

  getEmoji(int ratingsEmoji) {
    switch (ratingsEmoji) {
      case 1:
        return AssetImages.one_star;
      case 2:
        return AssetImages.two_star;
      case 3:
        return AssetImages.three_star;
      case 4:
        return AssetImages.four_star;
      case 5:
        return AssetImages.five_star;
      default:
        return null;
    }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initConnectivityListener();
    _loadProfile();
    _checkNotificationPermission();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _connectivitySub?.cancel();
    super.dispose();
  }

  Future<void> shareApp() async {
    final String appLink =
        AppUrls.rateUs;

    final String content = '''
Lost something or found something? Let Findora bring it back together!
Lost something or found someone else's item?
Share Findora today and help turn lost into found. Download now!
$appLink
''';

    await SharePlus.instance.share(
      ShareParams(
        text: content,
        title: 'Findora',
      ),
    );
  }


  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _checkNotificationPermission();
    }
  }

  void _initConnectivityListener() async {
    // Check initial state
    final results = await Connectivity().checkConnectivity();
    _updateOfflineStatus(results);

    // Listen for changes
    _connectivitySub = Connectivity().onConnectivityChanged.listen((results) {
      _updateOfflineStatus(results);
    });
  }

  void _updateOfflineStatus(List<ConnectivityResult> results) {
    final offline = results.contains(ConnectivityResult.none) || results.isEmpty;
    if (!mounted) return;
    setState(() {
      _isOffline = offline;
    });

    if (!offline && profile == null) {
      _loadProfile();
    }
  }


  // Check current permission status and sync the switch on screen load
  Future<void> _checkNotificationPermission() async {
    final status = await Permission.notification.status;
    final osGranted = status.isGranted;
    final storedPref = AppPreferences.getUserNotificationSetting();

    // If OS permission was revoked outside the app, force the stored preference to off
    if (!osGranted && storedPref) {
      await AppPreferences.setUserNotificationSetting(false);
    }

    final finalSetting = osGranted && AppPreferences.getUserNotificationSetting();
    if (!mounted) return;
    setState(() {
      isEnable = finalSetting;
    });
  }

  // Called when user taps the switch
  Future<void> _onNotificationToggle(bool value) async {
    if (value) {
      final status = await Permission.notification.status;
      if (!mounted) return;

      if (status.isGranted) {
        await AppPreferences.setUserNotificationSetting(true);
        setState(() => isEnable = true);
      } else {
        await AppDialogue.showPopup(
          context: context,
          content: const NotificationPermissionPopup(),
        );
        final newStatus = await Permission.notification.status;
        if (!mounted) return;
        if (newStatus.isGranted) {
          await AppPreferences.setUserNotificationSetting(true);
          setState(() => isEnable = true);
        } else {
          await AppPreferences.setUserNotificationSetting(false);
          setState(() => isEnable = false);
        }
      }
    } else {
      await AppPreferences.setUserNotificationSetting(false);
      setState(() => isEnable = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.white,
      appBar: AppBar(toolbarHeight: 0, backgroundColor: AppColors.primaryColor),
      body: SafeArea(
        child: Stack(
          children: [
            SingleChildScrollView(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.start,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Builder(
                    builder: (context) {
                      final String? profileImageUrl =
                      profile?.profileImageUrl?.trim();

                      final bool hasProfileImage = AvatarUtils.isValid(profileImageUrl);

                      return CircleAvatar(
                        radius: 40,
                        backgroundColor:
                        AppColors.fieldGrey.withAlpha(40),
                        child: hasProfileImage
                            ? ClipOval(
                          child: CachedNetworkImage(
                            imageUrl: AvatarUtils.clean(profileImageUrl),
                            width: 80,
                            height: 80,
                            fit: BoxFit.cover,
                            placeholder: (context, url) {
                              return const SizedBox(
                                width: 80,
                                height: 80,
                                child: Center(
                                  child: CircularProgressIndicator(),
                                ),
                              );
                            },
                            errorWidget:
                                (context, url, error) {
                              return const Icon(
                                Icons.person,
                                size: 40,
                              );
                            },
                          ),
                        )
                            : const Icon(
                          Icons.person,
                          size: 40,
                        ),
                      );
                    },
                  ),
                  const SizedBox(height: 15),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    decoration: BoxDecoration(
                      color: AppColors.idCardColor,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: AppText(
                      text: 'ID : ${profile?.userUid ?? ''}',
                      fontWeight: FontWeight.w500,
                      fontSize: 10,
                      color: AppColors.primaryColor,
                    ),
                  ),
                  const SizedBox(height: 15),
                  AppButton(
                    width: AppUtils.isTab ? 200 : 150,
                    title: "Edit Profile",
                    onTap: _isLoadingProfile ? null : () async {
                      final userId = AppPreferences.getUserId();
                      if (userId == null) return;

                      setState(() => _isLoadingProfile = true);
                      final result = await authController.getProfile(userId: userId);

                      if (!mounted) {
                        _isLoadingProfile = false;
                        return;
                      }

                      if (result.status == 1 && result.data != null) {
                        await context.pushNamed(
                          AppRoutes.profileScreen,
                          extra: result.data!.copyWith(isFromEdit: true),
                        );
                        if (!mounted) return;
                        setState(() => _isLoadingProfile = false);
                        await _loadProfile();
                      } else {
                        setState(() => _isLoadingProfile = false);
                        AppDialogue.showPopup(
                          context: context,
                          content: AppText(text: result.message),
                        );
                      }
                    },
                    height: 35,
                    fontSize: 12,
                    prefixIcon: AssetImages.pen,
                  ).padHorizontal(105),

                  SizedBox(height: 15),

                  AppContainer(
                    widget: Column(
                      children: [
                        buildSettingTile(
                          image: AssetImages.bell,
                          title: 'Notifications',
                          trailingIcon: Transform.scale(
                            scale: 0.8,
                            child: Switch(
                              materialTapTargetSize:
                              MaterialTapTargetSize.shrinkWrap,
                              padding: EdgeInsets.zero,
                              activeColor: AppColors.white,
                              activeTrackColor: AppColors.primaryColor,
                              inactiveThumbColor: AppColors.grey,
                              // inactiveTrackCol or: Colors.grey.shade300,
                              value: isEnable,
                              // onChanged: (e) {
                              //   isEnable = !isEnable;
                              //   setState(() {});
                              // },

                              onChanged: _onNotificationToggle,
                            ),
                          ),
                          onTap: () {},
                        ),

                        Divider(),
                        buildSettingTile(
                          image: AssetImages.termsConditions,
                          title: 'Terms & Conditions',
                          trailingIcon: AppIconWidget(
                            assetPath: AssetImages.iosForward,
                          ),
                          onTap: () {
                            AppRoutes.pushNamed(
                              AppRoutes.webViewScreen,
                              arguments: WebViewModel(
                                appbar: CustomAppBar(
                                  title: "Terms and Condition",
                                  leadingSvg: AssetImages.backArrow,
                                ),
                                link: AppUrls.termsAndConditions,
                                isGenerateUrl: true,
                              ),
                            );
                          },
                        ),

                        Divider(),
                        buildSettingTile(
                          image: AssetImages.feedBack,
                          title: 'Feedback',
                          trailingIcon: AppIconWidget(
                            assetPath: AssetImages.iosForward,
                          ),
                          onTap: () {
                            AppRoutes.pushNamed(
                              AppRoutes.webViewScreen,
                              arguments: WebViewModel(
                                appbar: CustomAppBar(
                                  title: "Feedback",
                                  leadingSvg: AssetImages.backArrow,
                                ),
                                link: AppUrls.feedBackURL,
                                isGenerateUrl: true,
                                webViewType: WebViewType.feedback,
                              ),
                            );
                          },
                        ),
                        Divider(),
                        buildSettingTile(
                          image: AssetImages.aboutUs,
                          title: 'About us',
                          trailingIcon: AppIconWidget(
                            assetPath: AssetImages.iosForward,
                          ),
                          onTap: () {
                            AppRoutes.pushNamed(
                              AppRoutes.webViewScreen,
                              arguments: WebViewModel(
                                appbar: CustomAppBar(
                                  title: "About Us",
                                  leadingSvg: AssetImages.backArrow,
                                ),
                                link: AppUrls.aboutUsURL,
                                isGenerateUrl: true,
                              ),
                            );
                          },
                        ),

                        Divider(),

                        buildSettingTile(
                          image: AssetImages.privacyPolicy,
                          title: 'Privacy & Policy',
                          trailingIcon: AppIconWidget(
                            assetPath: AssetImages.iosForward,
                          ),
                          onTap: () {
                            AppRoutes.pushNamed(
                              AppRoutes.webViewScreen,
                              arguments: WebViewModel(
                                appbar: CustomAppBar(
                                  title: "Privacy & Policy",
                                  leadingSvg: AssetImages.backArrow,
                                ),
                                link: AppUrls.privacyPolicyLink,
                                isGenerateUrl: true,
                              ),
                            );
                          },
                        ),
                        Divider(),
                        buildSettingTile(
                          image: AssetImages.privacyPolicy,
                          title: 'Disclaimer',
                          trailingIcon: AppIconWidget(
                            assetPath: AssetImages.iosForward,
                          ),
                          onTap: () {
                            AppDialogue.showPopup(
                              context: context,
                              content: DisclaimerPopUP(isFromOnBoard: false),
                            );
                            // AppRoutes.pop();
                          },
                        ),
                        Divider(),
                        buildSettingTile(
                          image: AssetImages.star,
                          title: 'Rate Us',
                          trailingIcon: AppIconWidget(
                            assetPath: AssetImages.iosForward,
                          ),
                          onTap: () {
                            int rating = 5;
                            AppDialogue.showPopup(
                              showCloseIcon: true,
                              context: context,
                              content: StatefulBuilder(
                                builder: (context, setDialogState) {
                                  return Column(
                                    mainAxisSize: MainAxisSize.min,
                                    spacing: 15,
                                    children: [
                                      SizedBox(height: AppUtils.isTab ? 30 : 20),
                                      AppText(
                                        text: 'How are you feeling ? ',
                                        fontSize: 18,
                                        fontWeight: FontWeight.w600,
                                      ),

                                      CircleAvatar(
                                        radius: 25,
                                        child: AppIconWidget(
                                          assetPath:
                                          getEmoji(rating) ??
                                              AssetImages.one_star,
                                        ),
                                      ),
                                      Flexible(
                                        child: Row(
                                          mainAxisAlignment: MainAxisAlignment.center,
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: List.generate(
                                            5,
                                                (stars) => GestureDetector(
                                              onTap: () {
                                                setDialogState(() {
                                                  final selectedStar = stars + 1;

                                                  if (rating == selectedStar) {
                                                    rating = selectedStar - 1;
                                                  } else {
                                                    rating = selectedStar;
                                                  }
                                                });
                                              },
                                              child: AppIconWidget(
                                                assetPath: stars < rating
                                                    ? AssetImages.filled_star
                                                    : AssetImages.empty_star,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),

                                      AppButton(
                                        title: rating > 3 ? 'Submit' : 'Feedback',
                                        onTap: () async {
                                          Uri url = Uri.parse(AppUrls.rateUs);
                                          bool hasNet =
                                          await AppUtils.checkConnectivity();
                                          if (rating > 3) {
                                            if (hasNet) {
                                              if (!context.mounted) return;
                                              context.pop();
                                              await launchUrl(url);
                                            } else {
                                              if (!context.mounted) return;
                                              AppSnackBar.show(
                                                context: context,
                                                message:
                                                'PleaseCheck your Internet',
                                              );
                                            }
                                          } else {
                                            if (!context.mounted) return;
                                            context.pop();
                                            if (!context.mounted) return;
                                            AppRoutes.pushNamed(
                                              AppRoutes.webViewScreen,
                                              arguments: WebViewModel(
                                                link: AppUrls.feedBackURL,
                                                isGenerateUrl: true,
                                                webViewType: WebViewType.feedback,
                                                appbar: CustomAppBar(
                                                  title: 'Feedback',
                                                  leadingSvg: AssetImages.backArrow,
                                                ),
                                              ),
                                            );
                                          }
                                        },
                                      ).padHorizontal(50),
                                    ],
                                  );
                                },
                              ),
                            );
                          },
                        ),
                        Divider(),

                        buildSettingTile(
                          image: AssetImages.shareApp,
                          title: 'Share App',
                          // trailingIcon: AppIconWidget(
                          //   assetPath: AssetImages.iosForward,
                          // ),
                          onTap: () {
                            shareApp();
                          },
                        ),
                        Divider(),
                        buildSettingTile(
                          image: AssetImages.deleteAccount,
                          title: 'Delete Account',
                          trailingIcon: AppIconWidget(
                            assetPath: AssetImages.iosForward,
                          ),
                          onTap: () {
                            AppRoutes.pushNamed(AppRoutes.deleteAccountScreen);
                          },
                        ),
                        Divider(),
                        buildSettingTile(
                          image: AssetImages.logOut,
                          title: 'Logout',
                          trailingIcon: AppIconWidget(
                            assetPath: AssetImages.iosForward,
                          ),
                          onTap: () {
                            AppDialogue.showPopup(
                              context: context,
                              content: LogoutPopUp(),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ],
              ).pad(20),
            ),
            if (_isOffline)
              Container(
                color: Colors.white,
                child: const NoInternetWidget(),
              ),
          ],
        ),
      ),
    );
  }

  Widget buildSettingTile({
    required String image,
    required String title,
     Widget? trailingIcon,
    required void Function() onTap,
  }) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: double.infinity,
        child: Row(
          children: [
            AppIconWidget(
              assetPath: image,
              color: AppColors.black,
            ),
            SizedBox(width: 20),
            AppText(
              text: title,
              fontSize: 15,
              fontWeight: FontWeight.w500,
            ),
            Spacer(),
            trailingIcon ?? AppIconWidget(assetPath: AssetImages.iosForward),
          ],
        ).pad(),
      ),
    );
  }
  // Widget buildSettingTile({
  //   required String image,
  //   required String title,
  //   required Widget trailingIcon,
  //   required void Function() onTap,
  // }) {
  //   return GestureDetector(
  //     onTap: onTap,
  //     child: Container(
  //       child: Row(
  //         children: [
  //           AppIconWidget(assetPath: image, color: AppColors.black),
  //           SizedBox(width: 20),
  //           AppText(text: title, fontSize: 15, fontWeight: FontWeight.w500),
  //           Spacer(),
  //           trailingIcon,
  //         ],
  //       ).pad(),
  //     ),
  //   );
  // }
}
