import 'package:flutter/material.dart';

class AppColors {
  static const action = Color(0xFF1262B3);
  static const rule = Color(0xFF40779C);
  static const border = Color(0xFFD5E0E8);
  static const selected = Color(0xFFE4F2FF);
  static const navigation = Color(0xFF092537);
  static const navigationActive = Color(0xFF91DAFF);
  static const navigationRest = Color(0xFFD7E3EC);
  static const deep = Color(0xFF031722);
  static const navy = Color(0xFF103453);
  static const navy2 = Color(0xFF083B55);
  static const blueprint = Color(0xFF0D4E70);
  static const blueprintLine = Color(0xFF7DB9D8);
  static const glow = Color(0xFF8BD4FF);
  static const ink = Color(0xFF142B3D);
  static const muted = Color(0xFF536979);
  static const canvas = Color(0xFFF3F6F8);
  static const surface = Color(0xFFFCFDFC);
  static const surfaceAlt = Color(0xFFEFF6F8);
  static const green = Color(0xFF7DB9D8);
  static const greenDark = Color(0xFF125F9C);
  static const success = Color(0xFF106843);
  static const warning = Color(0xFF865000);
  static const danger = Color(0xFFB03236);
  static const purple = Color(0xFF8D6DDF);

  static Color status(String value) {
    switch (value.toLowerCase().trim()) {
      case "active":
      case "approved":
      case "offer_accepted":
      case "accepted":
      case "hired":
      case "paid":
        return success;
      case "offer_sent":
      case "pending":
      case "pending_review":
      case "in_review":
        return action;
      case "negotiation":
        return purple;
      case "rejected":
      case "offer_rejected":
      case "failed":
      case "expired":
      case "cancelled":
        return danger;
      case "paused":
      case "inactive":
      case "offer_withdrawn":
        return warning;
      default:
        return greenDark;
    }
  }
}

class AppAssets {
  static const logo = "assets/branding/stroyka_logo.svg";
  static const backgroundCranesYard = "assets/branding/app_bg_cranes_yard.png";
  static const backgroundWorkersCity =
      "assets/branding/app_bg_workers_city.png";
  static const backgroundForkliftSite =
      "assets/branding/app_bg_forklift_site.png";
  static const backgroundHighriseSunset =
      "assets/branding/app_bg_highrise_sunset.png";

  static const darkBackgrounds = [
    backgroundCranesYard,
    backgroundWorkersCity,
    backgroundForkliftSite,
    backgroundHighriseSunset,
  ];

  static const lightTextures = [
    "assets/branding/texture_light_triangles.jpg",
    "assets/branding/texture_light_cloud.jpg",
    "assets/branding/texture_light_dots.jpg",
  ];
}
