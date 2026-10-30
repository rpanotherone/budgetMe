# UX-THEME-3: Splash + onboarding (v1, In review)
File `ux-theme-3-onboarding.html`. Roles only. Frames: splash (normal, slow), slides 1-3, text 1.3, 1024; dark and light.
- Splash today is bare text + spinner; proposal: gradient hero (backgroundGradientStart to End), mark 72, wordmark ("Me" lavender dark / brand #6C2EFA light), 28 px ring spinner (accentText arc on field), caption "Restoring your session..." (live region), "Taking longer than usual. Still trying..." after ~8 s. Splash background equals the first screen's gradient: no flash between themes.
- Onboarding: BmScreen gradient, BmLogo + Skip (48), icon tile 64, title 24/800, body, pills, dots, Next / Get Started, ghost "I already have an account".
- Light rules: slide icon glyph colours use the glyph tone rule (dark graphic role, light *Text role: graphic roles are 2.1-2.9:1 on their own 18 % tint); pills use *Text roles; all pairs checked at the gradient position where the content sits (stop 0.4). 
- NEW dark finding D-9: active step dot is brand on the dark gradient start = 2.45:1; proposal accentText (light and dark a11y v1.1).
- Dots: active 22 px wide (shape), semantics "Page n of 3".
- Text scale (FE-045): column with flexible spacers, content scrolls; nothing clipped to 2.0x.
- Questions: (1) approve the richer splash (logo + gradient) over the current plain screen; (2) D-9 fix.
