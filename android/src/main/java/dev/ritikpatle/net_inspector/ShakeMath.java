package dev.ritikpatle.net_inspector;

public final class ShakeMath {
    private static final double GRAVITY_EARTH = 9.80665;

    private ShakeMath() {}

    public static boolean isShake(double x, double y, double z, double thresholdG) {
        double gForce = Math.sqrt(x * x + y * y + z * z) / GRAVITY_EARTH;
        return gForce >= thresholdG;
    }
}
