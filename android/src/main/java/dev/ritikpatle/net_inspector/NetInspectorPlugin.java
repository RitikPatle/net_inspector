package dev.ritikpatle.net_inspector;

import android.content.Context;
import android.hardware.SensorManager;

import androidx.annotation.NonNull;

import io.flutter.embedding.engine.plugins.FlutterPlugin;
import io.flutter.plugin.common.EventChannel;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;

public final class NetInspectorPlugin implements FlutterPlugin {
    private MethodChannel infoChannel;
    private EventChannel shakeChannel;
    private ShakeListener shakeListener;

    @Override
    public void onAttachedToEngine(@NonNull FlutterPluginBinding binding) {
        SensorManager sm = null;
        try {
            sm = (SensorManager) binding.getApplicationContext().getSystemService(Context.SENSOR_SERVICE);
        } catch (Throwable ignored) {}

        shakeListener = new ShakeListener(sm);

        infoChannel = new MethodChannel(binding.getBinaryMessenger(), "dev.ritikpatle.net_inspector/shake_info");
        infoChannel.setMethodCallHandler(new MethodChannel.MethodCallHandler() {
            @Override
            public void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
                try {
                    if ("isAvailable".equals(call.method)) {
                        result.success(shakeListener.isAvailable());
                    } else {
                        result.notImplemented();
                    }
                } catch (Throwable t) {
                    result.success(false);
                }
            }
        });

        shakeChannel = new EventChannel(binding.getBinaryMessenger(), "dev.ritikpatle.net_inspector/shake");
        shakeChannel.setStreamHandler(shakeListener);
    }

    @Override
    public void onDetachedFromEngine(@NonNull FlutterPluginBinding binding) {
        if (shakeListener != null) {
            try {
                shakeListener.stop();
            } catch (Throwable ignored) {}
        }
        if (infoChannel != null) {
            infoChannel.setMethodCallHandler(null);
            infoChannel = null;
        }
        if (shakeChannel != null) {
            shakeChannel.setStreamHandler(null);
            shakeChannel = null;
        }
    }
}
