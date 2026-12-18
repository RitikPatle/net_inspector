/// In-app HTTP inspector for Flutter apps on Android and iOS.
///
/// Add `net_inspector` as a **dev dependency** and import it only from a
/// dev entrypoint outside `lib/` (for example `dev/main_dev.dart`), so that
/// release builds never contain it.
library;

export 'src/capture/dedupe.dart' show NetInspectorDedupe;
export 'src/capture/dio_interceptor.dart' show NetInspectorDioInterceptor;
export 'src/capture/http_client.dart' show NetInspectorHttpClient;
export 'src/core/body_codec.dart' show BodyCodec, BodyType, DecodedBody;
export 'src/core/call_store.dart' show CallStore;
export 'src/core/config.dart' show HeaderVisibility, InspectorConfig;
export 'src/core/mock_rule.dart' show MockResponseRule;
export 'src/core/models/net_call.dart' show NetCall, NetCallState;
export 'src/core/models/net_error.dart' show NetError;
export 'src/core/models/net_request.dart' show NetRequest;
export 'src/core/models/net_response.dart' show NetResponse;
export 'src/core/models/net_websocket.dart'
    show NetWebSocketFrame, WebSocketFrameDirection;
export 'src/core/redactor.dart' show Redactor;
export 'src/core/replayer.dart' show CallReplayer;
export 'src/core/settings.dart' show InspectorSettings;
export 'src/core/settings_store.dart' show SettingsStore;
export 'src/export/curl_exporter.dart' show CurlExporter;
export 'src/export/har_exporter.dart' show HarExporter;
export 'src/export/share.dart' show InspectorShare;
export 'src/export/system_share.dart' show ShareOutcome, SystemShare;
export 'src/export/text_exporter.dart' show TextExporter;
export 'src/net_inspector.dart' show NetInspector;
export 'src/triggers/floating_bubble.dart' show InspectorBubble;
export 'src/triggers/shake_detector.dart' show ShakeAvailability, ShakeDetector;
export 'src/ui/inspector_host.dart' show InspectorHost;
export 'src/ui/screens/call_detail_screen.dart' show CallDetailScreen;
export 'src/ui/screens/calls_screen.dart' show CallsScreen;
export 'src/ui/screens/settings_screen.dart' show SettingsScreen;
export 'src/ui/theme.dart' show InspectorTheme;
export 'src/ui/widgets/headers_view.dart' show HeadersView;
export 'src/ui/widgets/json_tree_view.dart' show JsonTreeView;
export 'src/ui/widgets/status_chip.dart' show StatusChip;
