package com.spenticals.common.text;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

import com.spenticals.common.exception.BadRequestException;
import org.junit.jupiter.api.Test;

class PhoneRulesTest {

    @Test
    void allSpellingsOfOneNumberNormaliseToTheSameE164() {
        for (String s : new String[] {"+919876543210", "+91 98765 43210", "+91-98765-43210", "(+91) 98765.43210",
                "+91 (98765) 43210", " +91 98765 43210 ", "9876543210", "98765 43210", "98765-43210", "(98765) 43210"}) {
            assertThat(PhoneRules.tryNormalize(s)).as(s).contains("+919876543210");
        }
    }

    @Test
    void indianTenDigitShorthandNeedsAFirstDigitOfSixToNine() {
        for (String first : new String[] {"6", "7", "8", "9"}) {
            assertThat(PhoneRules.tryNormalize(first + "123456789")).contains("+91" + first + "123456789");
        }
        for (String first : new String[] {"0", "1", "2", "3", "4", "5"}) {
            assertThat(PhoneRules.tryNormalize(first + "123456789")).as(first).isEmpty();
        }
        assertThat(PhoneRules.tryNormalize("09876543210")).isEmpty(); // 11 digits without +
        assertThat(PhoneRules.tryNormalize("919876543210")).isEmpty(); // 12 digits without +
    }

    @Test
    void e164BoundariesAreEightToFifteenDigits() {
        assertThat(PhoneRules.tryNormalize("+" + "1".repeat(7))).isEmpty();
        assertThat(PhoneRules.tryNormalize("+" + "1".repeat(8))).contains("+" + "1".repeat(8));
        assertThat(PhoneRules.tryNormalize("+" + "1".repeat(15))).contains("+" + "1".repeat(15));
        assertThat(PhoneRules.tryNormalize("+" + "1".repeat(16))).isEmpty();
    }

    @Test
    void rejectsLettersUnicodeDigitsMisplacedPlusAndEmpty() {
        String arabicIndicDigits = "+٩١٩٨٧٦٥٤٣٢١٠";
        for (String s : new String[] {"", "   ", "abc", "+91 98765 4321O", arabicIndicDigits,
                "＋919876543210", "++919876543210", "91+9876543210", "+", "+91 98765 43210 ext 5",
                "9876543210\u0000", "+91 9876543210"}) {
            assertThat(PhoneRules.tryNormalize(s)).as(s).isEmpty();
        }
        assertThat(PhoneRules.tryNormalize(null)).isEmpty();
        assertThatThrownBy(() -> PhoneRules.normalize("abc")).isInstanceOf(BadRequestException.class)
                .hasMessageContaining("international format");
    }
}
