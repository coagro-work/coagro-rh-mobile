/// Design tokens, transcribed from the Horilla Mobile design handoff (v2).
///
/// Plain `static const` rather than a ThemeExtension: there is one brand and
/// no dark mode, so the only thing an extension would buy -- swapping token
/// *values* at runtime -- buys nothing, while costing
/// `Theme.of(context).extension<..>()!` at every call site. If dark mode is
/// ever specified this becomes a find-and-replace, which is a fair trade for
/// not threading `context` through every widget that needs a colour.
library;

import 'package:flutter/widgets.dart';

/// Coagro RH brand palette.
///
/// Mirrors the web app's "Coagro Navy Theme" (horilla_theme/models.py), so the
/// phone and the browser read as one product. Navy #071E6A is about 14:1 on
/// white, so unlike the old Horilla red it is safe for small text as well as
/// fills; [brand] and [brandStrong] are therefore the same colour. The green
/// and orange of the Coagro Work mark live in [leaf] and [roof] for the rare
/// accent that is not navy.
abstract final class AppColors {
  static const brand = Color(0xFF071E6A); // web primary-600; logo text, accents
  static const brandStrong = Color(0xFF071E6A); // fills, accent text
  static const brandPressed = Color(0xFF05174F); // web primary-800
  static const brandTint = Color(0xFFEEF1F9); // web primary-100
  static const brandTintBorder = Color(0xFFD5DCEF); // web primary-300
  static const brandTintInk = Color(0xFF05174F);

  /// Brand fill on ink surfaces (tab bar, punch hero), where navy on navy
  /// would vanish. Web primary-700; white text on it is about 8:1.
  static const brandOnDark = Color(0xFF3B4D89);

  /// Coagro Work mark colours.
  static const leaf = Color(0xFF6BBB3B);
  static const roof = Color(0xFFF08A0A);

  static const ink = Color(0xFF14204A); // primary text; dark hero surfaces
  static const ink2 = Color(0xFF3A4566); // secondary body
  static const ink3 = Color(0xFF5A6380); // labels, meta
  static const ink4 = Color(0xFF9399AD); // muted meta, mono captions
  static const onDark2 = Color(0xFFAAB6DD); // secondary text on ink surfaces

  static const surface = Color(0xFFFFFFFF); // cards, app bars, tab bar
  static const bg = Color(0xFFF5F7FB); // screen background
  static const bg2 = Color(0xFFEEF1F7); // inset fields, quiet blocks

  static const line = Color(0xFFE2E7F0); // card borders
  static const line2 = Color(0xFFEEF1F6); // row dividers inside cards
  static const line3 = Color(0xFFCBD5E1); // dashed / attachment borders

  static const success = Color(0xFF1E7A54);
  static const successDot = Color(0xFF4CAF7D);
  static const warning = Color(0xFF9A6B12);
  static const warningBg = Color(0xFFFAF0DC);
  static const warningBorder = Color(0xFFEFDCB4);
  static const warningInk = Color(0xFF7A5410);
  static const danger = Color(0xFF8E2E22);
  static const dangerPressed = Color(0xFF73241B);
  static const dangerBg = Color(0xFFF7E4E0);
  static const dangerBorder = Color(0xFFE8BDB4);
  static const info = Color(0xFF2A5E8C);
  static const infoBg = Color(0xFFE6EEF5);
  static const infoBorder = Color(0xFFC9DBEA);
  static const infoInk = Color(0xFF1F4C74);

  /// Read status dot on the notifications screen.
  static const readDot = Color(0xFFDCE1EC);

  // v2 additions.

  /// Card border. Lighter than [line]: v2 cards carry a soft shadow, so the
  /// border only has to separate white from the #F5F7FB background.
  static const cardBorder = Color(0xFFE8ECF4);

  /// Approved / resolved status chip fill.
  static const successBg = Color(0xFFE4F2EA);

  /// The toast's Undo action -- the warm Coagro roof tone, readable on ink.
  static const toastAction = Color(0xFFF5B85C);

  /// Inset tiles and dividers on ink surfaces.
  static const onDarkTile = Color(0x12FFFFFF); // rgba(255,255,255,0.07)
  static const onDarkLine = Color(0x24FFFFFF); // rgba(255,255,255,0.14)
}

/// The handoff's spacing scale. Values outside it are a design question, not
/// an implementation one -- reach for the nearest step instead of inventing.
abstract final class AppSpace {
  static const x4 = 4.0;
  static const x6 = 6.0;
  static const x8 = 8.0;
  static const x10 = 10.0;
  static const x12 = 12.0;
  static const x14 = 14.0;
  static const x16 = 16.0;
  static const x18 = 18.0;
  static const x20 = 20.0;
  static const x28 = 28.0;

  /// Horizontal screen padding.
  static const screen = x16;

  /// Scroll bodies end with this much breathing room.
  static const scrollBottom = x28;
}

/// v2 radii: every surface four points rounder than v1.
abstract final class AppRadii {
  static const chip = 20.0;
  static const pill = 9999.0;
  static const button = 18.0;
  static const field = 16.0;
  static const card = 22.0;
  static const hero = 28.0;
  static const tile = 16.0; // inset tiles inside a card
  static const iconTile = 21.0; // the 62pt quick-action tiles
  static const avatar = 14.0; // squircle; handoff range 11-22
}

/// Type styles.
///
/// `PlusJakartaSans` for UI, `JetBrainsMono` for anything numeric, timestamped,
/// referenced or set in all-caps. Both are bundled -- see pubspec.
///
/// 10px is the floor in this product and is used only for mono eyebrow labels
/// and status chips.
abstract final class AppText {
  static const _ui = 'PlusJakartaSans';
  static const _mono = 'JetBrainsMono';

  /// 44/700 mono, tight. The punch clock, and nothing else.
  static const punchClock = TextStyle(
    fontFamily: _mono,
    fontSize: 44,
    fontWeight: FontWeight.w700,
    letterSpacing: -2,
    height: 1,
  );

  /// Screen hero number, e.g. net pay.
  static const heroNumber = TextStyle(
    fontFamily: _mono,
    fontSize: 33,
    fontWeight: FontWeight.w800,
    letterSpacing: -1.2,
  );

  static const statValue = TextStyle(
    fontFamily: _mono,
    fontSize: 24,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.8,
  );

  /// v2 app bar title: large, heavy, tight. Bars blend into the background,
  /// so the title's weight is what separates them from the content.
  static const appBarTitle = TextStyle(
    fontFamily: _ui,
    fontSize: 22,
    fontWeight: FontWeight.w800,
    letterSpacing: -0.5,
    height: 1.2,
    color: AppColors.ink,
  );

  static const cardTitle = TextStyle(
    fontFamily: _ui,
    fontSize: 14.5,
    fontWeight: FontWeight.w700,
    height: 1.35,
  );

  static const body = TextStyle(
    fontFamily: _ui,
    fontSize: 13,
    fontWeight: FontWeight.w400,
    height: 1.5,
  );

  static const meta = TextStyle(
    fontFamily: _ui,
    fontSize: 11.5,
    fontWeight: FontWeight.w400,
    color: AppColors.ink3,
  );

  /// Uppercase mono section label.
  static const eyebrow = TextStyle(
    fontFamily: _mono,
    fontSize: 10,
    fontWeight: FontWeight.w700,
    letterSpacing: 1.1,
    color: AppColors.ink4,
  );

  static const statusChip = TextStyle(
    fontFamily: _mono,
    fontSize: 10,
    fontWeight: FontWeight.w700,
    letterSpacing: 0.6,
  );

  static const tabLabel = TextStyle(
    fontFamily: _ui,
    fontSize: 10,
    fontWeight: FontWeight.w600,
  );

  /// General-purpose mono, for timestamps and references inline.
  static const mono = TextStyle(
    fontFamily: _mono,
    fontSize: 12,
    fontWeight: FontWeight.w400,
  );
}

/// v2 shadows. v1 was flat; v2 lifts cards with a soft two-layer shadow and
/// gives the primary button and floating chrome their own.
///
/// Values are the handoff's CSS box-shadows. Negative spread is what keeps
/// the large blurs from reading as a grey halo.
abstract final class AppShadows {
  /// `0 1px 2px rgba(20,32,74,.04), 0 8px 24px -12px rgba(20,32,74,.10)`
  static const card = [
    BoxShadow(color: Color(0x0A14204A), offset: Offset(0, 1), blurRadius: 2),
    BoxShadow(
      color: Color(0x1A14204A),
      offset: Offset(0, 8),
      blurRadius: 24,
      spreadRadius: -12,
    ),
  ];

  /// `0 12px 24px -12px rgba(7,30,106,.7)` -- primary buttons only.
  static const brandButton = [
    BoxShadow(
      color: Color(0xB3071E6A),
      offset: Offset(0, 12),
      blurRadius: 24,
      spreadRadius: -12,
    ),
  ];

  /// The ink punch hero.
  static const hero = [
    BoxShadow(
      color: Color(0x8C14204A),
      offset: Offset(0, 18),
      blurRadius: 40,
      spreadRadius: -18,
    ),
  ];

  /// Floating tab bar.
  static const tabBar = [
    BoxShadow(
      color: Color(0x8014204A),
      offset: Offset(0, 12),
      blurRadius: 30,
      spreadRadius: -12,
    ),
  ];

  /// Toast pill.
  static const toast = [
    BoxShadow(
      color: Color(0x9914204A),
      offset: Offset(0, 16),
      blurRadius: 36,
      spreadRadius: -14,
    ),
  ];

  /// Small floating controls: the back button, the logo tile.
  static const floating = [
    BoxShadow(color: Color(0x0F14204A), offset: Offset(0, 1), blurRadius: 2),
    BoxShadow(
      color: Color(0x3314204A),
      offset: Offset(0, 6),
      blurRadius: 16,
      spreadRadius: -8,
    ),
  ];
}

/// v2 press feedback: every tappable element scales to this on press.
const double kPressScale = 0.97;
const Duration kPressDuration = Duration(milliseconds: 150);

/// Minimum tappable size, in logical pixels. The handoff requires every
/// tappable row or button to clear this.
const double kMinHitTarget = 44;
