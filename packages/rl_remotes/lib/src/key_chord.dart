import 'package:meta/meta.dart';
import 'package:rl_core/rl_core.dart';
import 'package:rl_protocol/rl_protocol.dart';

import 'json_util.dart';

/// A chord resolved to the HID usage and modifier snapshot the wire expects.
@immutable
final class ResolvedKeyChord {
  const ResolvedKeyChord({required this.hidUsage, required this.modifiers});

  final int hidUsage;
  final Modifiers modifiers;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      (other is ResolvedKeyChord &&
          other.hidUsage == hidUsage &&
          other.modifiers == modifiers);

  @override
  int get hashCode => Object.hash(hidUsage, modifiers);

  @override
  String toString() =>
      'ResolvedKeyChord(usage: 0x${hidUsage.toRadixString(16)}, mods: 0x${modifiers.bits.toRadixString(16)})';
}

/// Key-name vocabulary shared by bundled remote JSON and its compiler.
///
/// Names are case-insensitive and ignore `_`, `-`, and spaces, so `arrowLeft`,
/// `arrow_left`, and `Arrow-Left` all mean the same key. The canonical names in
/// assets use the protocol's [HidKey] names or the common short forms (`enter`,
/// `escape`, `left`, `t`, `f5`, `numpad7`).
abstract final class RemoteKeyNames {
  /// Modifier token to the bit it adds.
  ///
  /// `primary` is handled separately because its bit depends on the platform:
  /// Command on macOS, Control everywhere else.
  static const Map<String, int> modifierBits = <String, int>{
    'control': Modifiers.leftControl,
    'ctrl': Modifiers.leftControl,
    'controlleft': Modifiers.leftControl,
    'leftcontrol': Modifiers.leftControl,
    'leftctrl': Modifiers.leftControl,
    'shift': Modifiers.leftShift,
    'shiftleft': Modifiers.leftShift,
    'leftshift': Modifiers.leftShift,
    'alt': Modifiers.leftAlt,
    'option': Modifiers.leftAlt,
    'opt': Modifiers.leftAlt,
    'altleft': Modifiers.leftAlt,
    'leftalt': Modifiers.leftAlt,
    'leftoption': Modifiers.leftAlt,
    'meta': Modifiers.leftMeta,
    'cmd': Modifiers.leftMeta,
    'command': Modifiers.leftMeta,
    'super': Modifiers.leftMeta,
    'win': Modifiers.leftMeta,
    'windows': Modifiers.leftMeta,
    'gui': Modifiers.leftMeta,
    'metaleft': Modifiers.leftMeta,
    'leftmeta': Modifiers.leftMeta,
    'leftcommand': Modifiers.leftMeta,
    'leftwin': Modifiers.leftMeta,
    'controlright': Modifiers.rightControl,
    'rightcontrol': Modifiers.rightControl,
    'rightctrl': Modifiers.rightControl,
    'shiftright': Modifiers.rightShift,
    'rightshift': Modifiers.rightShift,
    'altright': Modifiers.rightAlt,
    'rightalt': Modifiers.rightAlt,
    'rightoption': Modifiers.rightAlt,
    'altgr': Modifiers.rightAlt,
    'metaright': Modifiers.rightMeta,
    'rightmeta': Modifiers.rightMeta,
    'rightcommand': Modifiers.rightMeta,
    'rightwin': Modifiers.rightMeta,
  };

  /// True for the platform-resolved primary modifier token.
  static bool isPrimary(String raw) => normaliseToken(raw) == 'primary';

  /// Non-modifier key name to its HID usage.
  static const Map<String, int> keyUsages = <String, int>{
    // Letters.
    'a': HidKey.keyA,
    'b': HidKey.keyB,
    'c': HidKey.keyC,
    'd': HidKey.keyD,
    'e': HidKey.keyE,
    'f': HidKey.keyF,
    'g': HidKey.keyG,
    'h': HidKey.keyH,
    'i': HidKey.keyI,
    'j': HidKey.keyJ,
    'k': HidKey.keyK,
    'l': HidKey.keyL,
    'm': HidKey.keyM,
    'n': HidKey.keyN,
    'o': HidKey.keyO,
    'p': HidKey.keyP,
    'q': HidKey.keyQ,
    'r': HidKey.keyR,
    's': HidKey.keyS,
    't': HidKey.keyT,
    'u': HidKey.keyU,
    'v': HidKey.keyV,
    'w': HidKey.keyW,
    'x': HidKey.keyX,
    'y': HidKey.keyY,
    'z': HidKey.keyZ,

    // Digit row.
    '0': HidKey.digit0,
    '1': HidKey.digit1,
    '2': HidKey.digit2,
    '3': HidKey.digit3,
    '4': HidKey.digit4,
    '5': HidKey.digit5,
    '6': HidKey.digit6,
    '7': HidKey.digit7,
    '8': HidKey.digit8,
    '9': HidKey.digit9,
    'digit0': HidKey.digit0,
    'digit1': HidKey.digit1,
    'digit2': HidKey.digit2,
    'digit3': HidKey.digit3,
    'digit4': HidKey.digit4,
    'digit5': HidKey.digit5,
    'digit6': HidKey.digit6,
    'digit7': HidKey.digit7,
    'digit8': HidKey.digit8,
    'digit9': HidKey.digit9,

    // Editing and whitespace.
    'enter': HidKey.enter,
    'return': HidKey.enter,
    'escape': HidKey.escape,
    'esc': HidKey.escape,
    'backspace': HidKey.backspace,
    'back': HidKey.backspace,
    'tab': HidKey.tab,
    'space': HidKey.space,
    'spacebar': HidKey.space,

    // Punctuation.
    'minus': HidKey.minus,
    'hyphen': HidKey.minus,
    'equal': HidKey.equal,
    'equals': HidKey.equal,
    'bracketleft': HidKey.bracketLeft,
    'leftbracket': HidKey.bracketLeft,
    'lbracket': HidKey.bracketLeft,
    'bracketright': HidKey.bracketRight,
    'rightbracket': HidKey.bracketRight,
    'rbracket': HidKey.bracketRight,
    'backslash': HidKey.backslash,
    'semicolon': HidKey.semicolon,
    'quote': HidKey.quote,
    'apostrophe': HidKey.quote,
    'backquote': HidKey.backquote,
    'grave': HidKey.backquote,
    'tilde': HidKey.backquote,
    'comma': HidKey.comma,
    'period': HidKey.period,
    'dot': HidKey.period,
    'slash': HidKey.slash,
    'capslock': HidKey.capsLock,

    // Function row.
    'f1': HidKey.f1,
    'f2': HidKey.f2,
    'f3': HidKey.f3,
    'f4': HidKey.f4,
    'f5': HidKey.f5,
    'f6': HidKey.f6,
    'f7': HidKey.f7,
    'f8': HidKey.f8,
    'f9': HidKey.f9,
    'f10': HidKey.f10,
    'f11': HidKey.f11,
    'f12': HidKey.f12,
    'f13': HidKey.f13,
    'f14': HidKey.f14,
    'f15': HidKey.f15,
    'f16': HidKey.f16,
    'f17': HidKey.f17,
    'f18': HidKey.f18,
    'f19': HidKey.f19,
    'f20': HidKey.f20,

    // Navigation cluster.
    'printscreen': HidKey.printScreen,
    'prtsc': HidKey.printScreen,
    'scrolllock': HidKey.scrollLock,
    'pause': HidKey.pause,
    'break': HidKey.pause,
    'insert': HidKey.insert,
    'ins': HidKey.insert,
    'home': HidKey.home,
    'pageup': HidKey.pageUp,
    'pgup': HidKey.pageUp,
    'delete': HidKey.delete,
    'del': HidKey.delete,
    'end': HidKey.end,
    'pagedown': HidKey.pageDown,
    'pgdn': HidKey.pageDown,
    'arrowright': HidKey.arrowRight,
    'rightarrow': HidKey.arrowRight,
    'right': HidKey.arrowRight,
    'arrowleft': HidKey.arrowLeft,
    'leftarrow': HidKey.arrowLeft,
    'left': HidKey.arrowLeft,
    'arrowdown': HidKey.arrowDown,
    'downarrow': HidKey.arrowDown,
    'down': HidKey.arrowDown,
    'arrowup': HidKey.arrowUp,
    'uparrow': HidKey.arrowUp,
    'up': HidKey.arrowUp,

    // Numeric keypad.
    'numlock': HidKey.numLock,
    'numpaddivide': HidKey.numpadDivide,
    'numdivide': HidKey.numpadDivide,
    'numpadslash': HidKey.numpadDivide,
    'numpadmultiply': HidKey.numpadMultiply,
    'nummultiply': HidKey.numpadMultiply,
    'numpadstar': HidKey.numpadMultiply,
    'numpadsubtract': HidKey.numpadSubtract,
    'numsubtract': HidKey.numpadSubtract,
    'numpadminus': HidKey.numpadSubtract,
    'numpadadd': HidKey.numpadAdd,
    'numadd': HidKey.numpadAdd,
    'numpadplus': HidKey.numpadAdd,
    'numpadenter': HidKey.numpadEnter,
    'numenter': HidKey.numpadEnter,
    'numpad1': HidKey.numpad1,
    'numpad2': HidKey.numpad2,
    'numpad3': HidKey.numpad3,
    'numpad4': HidKey.numpad4,
    'numpad5': HidKey.numpad5,
    'numpad6': HidKey.numpad6,
    'numpad7': HidKey.numpad7,
    'numpad8': HidKey.numpad8,
    'numpad9': HidKey.numpad9,
    'numpad0': HidKey.numpad0,
    'num1': HidKey.numpad1,
    'num2': HidKey.numpad2,
    'num3': HidKey.numpad3,
    'num4': HidKey.numpad4,
    'num5': HidKey.numpad5,
    'num6': HidKey.numpad6,
    'num7': HidKey.numpad7,
    'num8': HidKey.numpad8,
    'num9': HidKey.numpad9,
    'num0': HidKey.numpad0,
    'numpaddecimal': HidKey.numpadDecimal,
    'numpadperiod': HidKey.numpadDecimal,
    'numpadpoint': HidKey.numpadDecimal,
    'numdecimal': HidKey.numpadDecimal,
    'nonusbackslash': HidKey.nonUsBackslash,
    'numpadequal': HidKey.numpadEqual,
    'application': HidKey.application,
    'contextmenu': HidKey.application,
    'menu': HidKey.menu,
    'power': HidKey.power,
    'undo': HidKey.undo,
    'cut': HidKey.cut,
    'copy': HidKey.copy,
    'paste': HidKey.paste,
    'find': HidKey.find,
  };

  /// Every canonical non-modifier key name that resolves.
  static Iterable<String> get knownKeyNames => keyUsages.keys;

  /// Resolves one key token, or returns `null` when it is not a key name.
  static int? usageFor(String raw) => keyUsages[normaliseToken(raw)];

  /// Resolves a chord token list for [platform].
  ///
  /// `primary` becomes Command on macOS and Control elsewhere. The chord must
  /// name exactly one non-modifier key; a lone modifier is accepted and taps
  /// that modifier key itself.
  static ResolvedKeyChord resolve(
    List<String> tokens,
    PlatformKind platform, {
    String path = 'keys',
  }) {
    if (tokens.isEmpty) {
      throw FormatException('$path must not be empty');
    }

    var modifiers = 0;
    int? keyUsage;

    for (var i = 0; i < tokens.length; i++) {
      final raw = tokens[i];
      final token = normaliseToken(raw);
      if (token.isEmpty) {
        throw FormatException('$path[$i] must not be empty');
      }

      if (token == 'primary') {
        modifiers |= platform.usesCommandModifier
            ? Modifiers.leftMeta
            : Modifiers.leftControl;
        continue;
      }

      final modifier = modifierBits[token];
      if (modifier != null) {
        modifiers |= modifier;
        continue;
      }

      final usage = keyUsages[token];
      if (usage == null) {
        throw FormatException('$path[$i]: unknown key name "$raw"');
      }
      if (keyUsage != null) {
        throw FormatException(
          '$path[$i]: chord has more than one non-modifier key',
        );
      }
      keyUsage = usage;
    }

    if (keyUsage == null) {
      final bits = Modifiers(modifiers);
      final usages = bits.toUsages();
      if (usages.length != 1) {
        throw FormatException(
          '$path: chord must include a non-modifier key',
        );
      }
      keyUsage = usages.single;
    }

    return ResolvedKeyChord(
      hidUsage: keyUsage,
      modifiers: Modifiers(modifiers),
    );
  }
}
