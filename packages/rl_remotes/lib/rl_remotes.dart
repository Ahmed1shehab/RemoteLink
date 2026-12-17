/// Remote definitions as pure data plus the compiler that turns their actions
/// into existing RemoteLink protocol messages.
///
/// This package has no Flutter dependency and adds no wire message types.
library;

export 'src/action.dart'
    show
        RemoteAction,
        RemoteKeyChordAction,
        RemoteLaunchAction,
        RemoteMediaAction,
        RemoteMouseAction,
        RemoteScrollAction,
        RemoteSequenceAction,
        RemoteSequenceStep,
        RemoteShortcutAction,
        RemoteTextAction,
        RemoteUrlAction,
        RemoteVolumeAction,
        maxSequenceDelayMs,
        maxSequenceSteps,
        parseRemoteAction;
export 'src/action_compiler.dart'
    show CompiledActionStep, compile, compileSteps;
export 'src/capability.dart' show RemoteCapability;
export 'src/control.dart'
    show
        RemoteAppList,
        RemoteButton,
        RemoteControl,
        RemoteDpad,
        RemoteGrid,
        RemoteProcessList,
        RemoteScrollWheel,
        RemoteTextPrompt,
        parseRemoteControl;
export 'src/key_chord.dart' show RemoteKeyNames, ResolvedKeyChord;
export 'src/localized_text.dart' show LocalizedText;
export 'src/remote_definition.dart' show RemoteDefinition;
