package dev.ritikpatle.net_inspector;

import android.hardware.Sensor;
import android.hardware.SensorEvent;
import android.hardware.SensorEventListener;
import android.hardware.SensorManager;

import io.flutter.plugin.common.EventChannel;

import java.util.Map;

public final class ShakeListener implements SensorEventListener, EventChannel.StreamHandler {
    private final SensorManager sensorManager;
    private EventChannel.EventSink sink;
    private double thresholdG = 1.8;
    private long debounceMs = 500;
    private long lastShakeTimestamp = 0;
    private float[] gravity = new float[3];

    public ShakeListener(SensorManager sensorManager) {
        this.sensorManager = sensorManager;
    }

    public boolean isAvailable() {
        if (sensorManager == null) return false;
        return sensorManager.getDefaultSensor(Sensor.TYPE_LINEAR_ACCELERATION) != null ||
               sensorManager.getDefaultSensor(Sensor.TYPE_ACCELEROMETER) != null;
    }

    @Override
    public void onListen(Object arguments, EventChannel.EventSink events) {
        this.sink = events;
        if (sensorManager == null) {
            if (sink != null) sink.success("unavailable");
            return;
        }

        if (arguments instanceof Map) {
            Map<?, ?> map = (Map<?, ?>) arguments;
            Object t = map.get("thresholdG");
            if (t instanceof Number) thresholdG = ((Number) t).doubleValue();
            Object d = map.get("debounceMs");
            if (d instanceof Number) debounceMs = ((Number) d).longValue();
        }

        Sensor sensor = sensorManager.getDefaultSensor(Sensor.TYPE_LINEAR_ACCELERATION);
        if (sensor == null) {
            sensor = sensorManager.getDefaultSensor(Sensor.TYPE_ACCELEROMETER);
        }

        if (sensor == null) {
            if (sink != null) sink.success("unavailable");
            return;
        }

        boolean registered = sensorManager.registerListener(this, sensor, SensorManager.SENSOR_DELAY_UI);
        if (registered) {
            if (sink != null) sink.success("listening");
        } else {
            if (sink != null) sink.success("unavailable");
        }
    }

    @Override
    public void onCancel(Object arguments) {
        stop();
        sink = null;
    }

    public void stop() {
        if (sensorManager != null) {
            try {
                sensorManager.unregisterListener(this);
            } catch (Throwable ignored) {}
        }
    }

    @Override
    public void onSensorChanged(SensorEvent event) {
        if (sink == null) return;
        try {
            float x = event.values[0];
            float y = event.values[1];
            float z = event.values[2];

            if (event.sensor.getType() == Sensor.TYPE_ACCELEROMETER) {
                gravity[0] = 0.8f * gravity[0] + 0.2f * x;
                gravity[1] = 0.8f * gravity[1] + 0.2f * y;
                gravity[2] = 0.8f * gravity[2] + 0.2f * z;
                x = x - gravity[0];
                y = y - gravity[1];
                z = z - gravity[2];
            }

            if (ShakeMath.isShake(x, y, z, thresholdG)) {
                long now = System.currentTimeMillis();
                if (now - lastShakeTimestamp >= debounceMs) {
                    lastShakeTimestamp = now;
                    sink.success("shake");
                }
            }
        } catch (Throwable ignored) {}
    }

    @Override
    public void onAccuracyChanged(Sensor sensor, int accuracy) {}
}
