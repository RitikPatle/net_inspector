import Foundation

public enum ShakeMath {
    /// Returns true when the acceleration vector is at least [thresholdG].
    ///
    /// `x`, `y` and `z` must be in **g**, which is what CoreMotion reports
    /// (`userAcceleration` and `acceleration`). Do not divide by 9.81 here.
    /// (Android reports m/s², so its `ShakeMath.java` does divide.)
    public static func isShake(x: Double, y: Double, z: Double, thresholdG: Double) -> Bool {
        return (x * x + y * y + z * z).squareRoot() >= thresholdG
    }
}
