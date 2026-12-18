package dev.ritikpatle.net_inspector;

import static org.junit.Assert.assertFalse;
import static org.junit.Assert.assertTrue;

import org.junit.Test;

public class ShakeMathTest {
    // Android reports m/s^2, so 1 g is about 9.80665.
    @Test
    public void restingPhoneIsNotAShake() {
        assertFalse(ShakeMath.isShake(0, 0, 0, 1.8));
    }

    @Test
    public void justBelowThresholdIsNotAShake() {
        assertFalse(ShakeMath.isShake(1.7 * 9.80665, 0, 0, 1.8));
    }

    @Test
    public void aboveThresholdIsAShake() {
        assertTrue(ShakeMath.isShake(2.5 * 9.80665, 0, 0, 1.8));
    }

    @Test
    public void usesTheWholeVector() {
        assertTrue(ShakeMath.isShake(1.5 * 9.80665, 1.5 * 9.80665, 0, 1.8));
    }
}
