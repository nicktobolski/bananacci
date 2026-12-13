#Requires AutoHotkey v2.0
#SingleInstance Force  ; relaunching (Start menu, update, uninstall) silently replaces the running copy

; ========================================
; BANANACCI VOLUME - VOLUME CONTROL PACKAGE
; ========================================
; A user-friendly volume control package with 14-step increments and banana emoji feedback
; For non-technical Windows users

; ========================================
; GLOBAL VARIABLES
; ========================================

; Initialize global variables for volume GUI
global volumeGUI := ""
global emojiRenderer := ""  ; Direct2D/DirectWrite state, created once and reused

; Define volume levels - single source of truth for both control and display
global VOLUME_LEVELS := [0, 1, 3, 5, 8, 13, 21, 32, 44, 57, 70, 83, 92, 100]

; Overlay size relative to the original design (1.0 = 36pt bananas). The overlay is
; sized from the measured banana track, so it stays centered at any value.
global BANANA_SIZE := 0.8

; The emoji the overlay is made of. Users pick it in Settings (tray icon > Settings...);
; it's saved in SETTINGS_FILE and loaded at startup.
global DEFAULT_EMOJI := "🍌"
global OVERLAY_EMOJI := DEFAULT_EMOJI
global SETTINGS_FILE := A_AppData . "\Bananacci Volume\settings.ini"
global settingsGui := ""
global settingsOpenEmoji := DEFAULT_EMOJI  ; the emoji when Settings opened, restored by Undo
global settingsBoxText := ""  ; what the Settings emoji box held after its last tidy-up

; Regex for one whole emoji: a flag (pair of regional indicators), or a character plus its
; variation selector / skin tone / keycap / tag marks, chained with zero-width joiners.
; (AutoHotkey's \X predates modern emoji: it splits 👍🏽, 🏳️‍🌈 and flags apart.)
global EMOJI_MARKS := "\x{FE0E}\x{FE0F}\x{20E3}\x{1F3FB}-\x{1F3FF}\x{E0020}-\x{E007F}"
global EMOJI_PART := "[^\x{200D}" . EMOJI_MARKS . "][" . EMOJI_MARKS . "]*"
global EMOJI_CLUSTER := "(?:[\x{1F1E6}-\x{1F1FF}]{2}|" . EMOJI_PART . "(?:\x{200D}" . EMOJI_PART . ")*)"

; Gap (in 96-DPI pixels) between the bottom of the overlay and the top of whatever is
; visible at the bottom of the screen: the taskbar when it's shown, else the screen edge.
; While the overlay is up it follows an auto-hide taskbar sliding in and out.
global OVERLAY_GAP := 36
global overlayAnchorX := 0   ; current (animated) anchor the banana track is centered on
global overlayAnchorY := 0

; App identity
global APP_NAME := "Bananacci Volume"
global APP_VERSION := "dev"  ; replaced with the tag version by the release build
global STARTUP_LNK := A_Startup . "\Bananacci Volume.lnk"

; ========================================
; VOLUME CONTROL HOTKEYS
; ========================================

; Volume Up (14-step curve)
Volume_Up::
{
    ; Get current volume
    currentVolume := SoundGetVolume()
    
    ; Calculate new volume using 14-step curve
    newVolume := GetNextVolumeStep(currentVolume, true)
    
    ; Unmute if going from 0 to higher volume
    if (currentVolume = 0 && newVolume > 0)
    {
        SoundSetMute(false)  ; Unmute the system
    }
    
    ; Fade to new volume smoothly
    FadeVolume(currentVolume, newVolume)
    
    ; Show custom volume indicator
    ShowVolumeIndicator(newVolume)
}

; Volume Down (14-step curve)
Volume_Down::
{
    ; Get current volume
    currentVolume := SoundGetVolume()
    
    ; Calculate new volume using 14-step curve
    newVolume := GetNextVolumeStep(currentVolume, false)
    
    ; Fade to new volume smoothly
    FadeVolume(currentVolume, newVolume)
    
    ; Show custom volume indicator
    ShowVolumeIndicator(newVolume)
}

; ========================================
; VOLUME CONTROL FUNCTIONS
; ========================================

; Function to calculate next volume level using our defined volume levels
GetNextVolumeStep(currentVolume, increase := true)
{
    ; Use global volume levels as single source of truth
    global VOLUME_LEVELS
    volumeSteps := VOLUME_LEVELS
    
    ; Find the closest step to current volume
    closestStep := 1
    closestDistance := 100
    
    Loop volumeSteps.Length
    {
        distance := Abs(currentVolume - volumeSteps[A_Index])
        if (distance < closestDistance)
        {
            closestDistance := distance
            closestStep := A_Index
        }
    }
    
    ; Calculate next step
    if (increase)
    {
        nextStep := Min(closestStep + 1, volumeSteps.Length)
    }
    else
    {
        nextStep := Max(closestStep - 1, 1)
    }
    
    ; Return the volume for the next step
    return volumeSteps[nextStep]
}

; Function to fade volume smoothly between two levels
FadeVolume(startVolume, endVolume, duration := 50)
{
    ; Calculate the difference and number of steps
    volumeDiff := endVolume - startVolume
    steps := 10  ; Number of steps for smooth fade
    stepDuration := duration / steps
    stepSize := volumeDiff / steps
    
    ; Start the fade timer
    SetTimer(FadeStep, stepDuration)
    
    ; Store fade data in global variables
    global fadeData := {
        currentStep: 0,
        totalSteps: steps,
        startVolume: startVolume,
        stepSize: stepSize,
        targetVolume: endVolume
    }
}

; Function called by timer to perform each fade step
FadeStep()
{
    global fadeData
    
    ; Increment step
    fadeData.currentStep++
    
    ; Calculate current volume
    currentVolume := fadeData.startVolume + (fadeData.stepSize * fadeData.currentStep)
    
    ; Ensure we don't exceed target volume
    if (fadeData.stepSize > 0)
        currentVolume := Min(currentVolume, fadeData.targetVolume)
    else
        currentVolume := Max(currentVolume, fadeData.targetVolume)
    
    ; Set the volume
    SoundSetVolume(currentVolume)
    
    ; Stop timer if we've reached the target
    if (fadeData.currentStep >= fadeData.totalSteps)
    {
        SetTimer(FadeStep, 0)  ; Stop the timer
        SoundSetVolume(fadeData.targetVolume)  ; Ensure exact target volume
    }
}

; Function to show custom volume indicator
ShowVolumeIndicator(volume)
{
    ; Use global volume levels as single source of truth
    global VOLUME_LEVELS, OVERLAY_EMOJI
    volumeSteps := VOLUME_LEVELS
    currentStep := 0  ; Start at 0 for no bananas
    
    Loop volumeSteps.Length
    {
        if (volume <= volumeSteps[A_Index])
        {
            currentStep := A_Index - 1  ; Subtract 1 to get correct banana count
            break
        }
    }
    
    ; Create a visual bar representation matching our volume levels
    barLength := VOLUME_LEVELS.Length - 1  ; Maximum bananas = number of levels - 1 (since 0 shows no bananas)
    filledBars := currentStep
    emptyBars := barLength - filledBars
    
    ; Create the visual bar using loops (fixed positions)
    filledPart := ""
    emptyPart := ""
    
    Loop filledBars
        filledPart .= OVERLAY_EMOJI
    
    Loop emptyBars
        emptyPart .= " "
    
    visualBar := filledPart . emptyPart
    
    ; Show custom GUI, centered horizontally (vertical position follows the taskbar)
    ShowVolumeGUI(visualBar, A_ScreenWidth // 2)
}

; Function to show custom volume GUI with full-color bananas
; Uses a per-pixel-alpha layered window painted by Direct2D/DirectWrite, which
; (unlike the classic GDI Text control) can render color emoji fonts.
ShowVolumeGUI(visualBar, xPos)
{
    global volumeGUI, emojiRenderer, BANANA_SIZE, overlayAnchorX, overlayAnchorY

    scale := A_ScreenDPI / 96 * BANANA_SIZE
    if (!emojiRenderer)
        InitEmojiRenderer(scale)  ; needed first: the overlay's height sets its anchor

    ; Create GUI if it doesn't exist (RenderBananas sets its real size and position)
    if (!volumeGUI)
    {
        ; Appear right where we belong; afterwards FollowTaskbar animates any changes
        overlayAnchorY := OverlayTargetAnchorY()
        volumeGUI := Gui()
        ; E0x20 = click-through, E0x80000 = layered window (per-pixel alpha)
        volumeGUI.Opt("+AlwaysOnTop -Caption +ToolWindow +E0x20 +E0x80000")
        volumeGUI.Show("x" . xPos . " y" . Round(overlayAnchorY) . " NoActivate")
        SetTimer(FollowTaskbar, 16)
    }
    overlayAnchorX := xPos

    ; Paint the bananas (also positions and sizes the window)
    RenderBananas(visualBar, xPos, Round(overlayAnchorY), scale)

    ; Reset timer to destroy GUI after 1.5 seconds (restart on each key press)
    SetTimer(DestroyVolumeGUI, 0)  ; Stop any existing timer first
    SetTimer(DestroyVolumeGUI, -1500)  ; Start new timer
}

; Function to destroy volume GUI
DestroyVolumeGUI()
{
    global volumeGUI
    SetTimer(FollowTaskbar, 0)
    try
        volumeGUI.Destroy()
    volumeGUI := ""
}

; ========================================
; TASKBAR-AWARE POSITIONING
; ========================================

; Function to get the y of the top of whatever is visible at the bottom of the primary
; screen: the taskbar's top edge while it's on screen (including mid-slide for an
; auto-hide taskbar), or the screen's bottom edge when it's hidden or not at the bottom.
TaskbarVisibleTop()
{
    try
        WinGetPos(, &y, &w, &h, "ahk_class Shell_TrayWnd")
    catch
        return A_ScreenHeight  ; no taskbar (e.g. Explorer restarting)
    if (w < h || y + h / 2 < A_ScreenHeight / 2)
        return A_ScreenHeight  ; vertical or top taskbar: nothing to dodge at the bottom
    return Max(0, Min(y, A_ScreenHeight))  ; a hidden auto-hide taskbar leaves ~2 px
}

; Function to compute the anchor y so the overlay's bottom edge sits OVERLAY_GAP
; (DPI-scaled) above visibleTop. Pairs with ComputeOverlayRect's y := anchorY - h // 2.
ComputeAnchorY(visibleTop, overlayH, dpi)
{
    global OVERLAY_GAP
    return visibleTop - Round(OVERLAY_GAP * dpi / 96) - (overlayH - overlayH // 2)
}

; Function to get where the overlay's anchor should be right now
OverlayTargetAnchorY()
{
    global emojiRenderer
    return ComputeAnchorY(TaskbarVisibleTop(), emojiRenderer.height, A_ScreenDPI)
}

; Timer (~60 Hz while the overlay is up): ease the overlay toward its target so it
; slides along when an auto-hide taskbar appears or disappears
FollowTaskbar()
{
    global volumeGUI, emojiRenderer, overlayAnchorX, overlayAnchorY
    if (!volumeGUI || !emojiRenderer)
    {
        SetTimer(FollowTaskbar, 0)
        return
    }

    diff := OverlayTargetAnchorY() - overlayAnchorY
    if (diff = 0)
        return
    overlayAnchorY := Abs(diff) < 1 ? overlayAnchorY + diff : overlayAnchorY + diff * 0.3

    ; Move only (no repaint): SWP_NOSIZE | SWP_NOZORDER | SWP_NOACTIVATE
    r := emojiRenderer
    rect := ComputeOverlayRect(overlayAnchorX, Round(overlayAnchorY), r.trackW, r.trackH, r.scale)
    DllCall("user32\SetWindowPos", "Ptr", volumeGUI.Hwnd, "Ptr", 0
        , "Int", rect.x, "Int", rect.y, "Int", 0, "Int", 0, "UInt", 0x15)
}

; ========================================
; COLOR EMOJI RENDERER (Direct2D + DirectWrite)
; ========================================

; Function to lazily create the Direct2D/DirectWrite resources
InitEmojiRenderer(scale)
{
    global emojiRenderer

    r := {d2dFactory: 0, dwFactory: 0, textFormat: 0, target: 0, brush: 0
        , memDC: 0, dib: 0, oldBmp: 0, width: 0, height: 0, scale: scale, trackW: 0, trackH: 0
        , bananaRT: 0, bananaBmp: 0, dc: 0, shadowFx: 0, shadowImg: 0, shadowReady: false}

    ; --- Factories ---
    ; Pin the DLLs: DllCall would otherwise unload them after each call,
    ; leaving the COM objects they created pointing at freed code.
    DllCall("LoadLibrary", "Str", "d2d1.dll", "Ptr")
    DllCall("LoadLibrary", "Str", "dwrite.dll", "Ptr")

    iidD2D := Buffer(16)
    DllCall("ole32\IIDFromString", "WStr", "{06152247-6f50-465a-9245-118bfd3b6007}", "Ptr", iidD2D)
    DllCall("d2d1\D2D1CreateFactory", "Int", 0, "Ptr", iidD2D, "Ptr", 0, "Ptr*", &d2dFactory := 0, "HRESULT")
    r.d2dFactory := d2dFactory

    r.dwFactory := CreateDWriteFactory()

    ; --- Text format: Segoe UI Emoji, 36pt at BANANA_SIZE 1.0 (in pixels for this DPI) ---
    fontPx := BananaFontPx(scale)
    r.textFormat := CreateBananaTextFormat(r.dwFactory, fontPx)

    ; --- Measure the full banana track; the window is sized to fit it exactly ---
    track := MeasureBananaTrack(r.dwFactory, fontPx)
    r.trackW := track.width
    r.trackH := track.height
    rect := ComputeOverlayRect(0, 0, r.trackW, r.trackH, scale)

    ; --- Off-screen 32bpp premultiplied-alpha DIB the window is painted from ---
    r.width := rect.w
    r.height := rect.h
    r.memDC := DllCall("gdi32\CreateCompatibleDC", "Ptr", 0, "Ptr")
    bmi := Buffer(40, 0)                       ; BITMAPINFOHEADER
    NumPut("UInt", 40, bmi, 0)                 ; biSize
    NumPut("Int", r.width, bmi, 4)             ; biWidth
    NumPut("Int", -r.height, bmi, 8)           ; biHeight (negative = top-down)
    NumPut("UShort", 1, bmi, 12)               ; biPlanes
    NumPut("UShort", 32, bmi, 14)              ; biBitCount
    r.dib := DllCall("gdi32\CreateDIBSection", "Ptr", r.memDC, "Ptr", bmi, "UInt", 0
        , "Ptr*", &bits := 0, "Ptr", 0, "UInt", 0, "Ptr")
    r.oldBmp := DllCall("gdi32\SelectObject", "Ptr", r.memDC, "Ptr", r.dib, "Ptr")

    emojiRenderer := r
    CreateEmojiRenderTarget()

    ; The renderer is rebuilt whenever the emoji changes; register the cleanup only once
    static exitRegistered := false
    if (!exitRegistered)
        OnExit(ReleaseEmojiRenderer), exitRegistered := true
}

; Function to create a DirectWrite factory (caller releases it with ObjRelease)
CreateDWriteFactory()
{
    DllCall("LoadLibrary", "Str", "dwrite.dll", "Ptr")  ; pinned, see InitEmojiRenderer
    iidDW := Buffer(16)
    DllCall("ole32\IIDFromString", "WStr", "{b859ee5a-d838-4b5b-a2e8-1adc7d93db48}", "Ptr", iidDW)
    DllCall("dwrite\DWriteCreateFactory", "Int", 0, "Ptr", iidDW, "Ptr*", &dwFactory := 0, "HRESULT")
    return dwFactory
}

; Function to get the banana font size in pixels: 36pt at scale 1.0 (36pt * 96/72 = 48px)
BananaFontPx(scale)
{
    return 48 * scale
}

; Function to create the banana text format (caller releases it with ObjRelease)
CreateBananaTextFormat(dwFactory, fontPx)
{
    ; IDWriteFactory::CreateTextFormat (vtable 15)
    ComCall(15, dwFactory, "WStr", "Segoe UI Emoji", "Ptr", 0
        , "Int", 400   ; DWRITE_FONT_WEIGHT_NORMAL
        , "Int", 0     ; DWRITE_FONT_STYLE_NORMAL
        , "Int", 5     ; DWRITE_FONT_STRETCH_NORMAL
        , "Float", fontPx, "WStr", "en-us", "Ptr*", &textFormat := 0)
    ComCall(5, textFormat, "Int", 1)  ; IDWriteTextFormat::SetWordWrapping(NO_WRAP)
    ComCall(4, textFormat, "Int", 2)  ; IDWriteTextFormat::SetParagraphAlignment(CENTER)
    return textFormat
}

; Function to measure a run of emoji with DirectWrite; returns {width, height, lines}
; in pixels. count defaults to the full track (one emoji per volume step above 0);
; emoji defaults to the user's chosen OVERLAY_EMOJI.
MeasureBananaTrack(dwFactory, fontPx, count := "", emoji := "")
{
    global VOLUME_LEVELS, OVERLAY_EMOJI
    if (count = "")
        count := VOLUME_LEVELS.Length - 1
    if (emoji = "")
        emoji := OVERLAY_EMOJI
    text := ""
    Loop count
        text .= emoji

    textFormat := CreateBananaTextFormat(dwFactory, fontPx)
    try
    {
        ; IDWriteFactory::CreateTextLayout (vtable 18)
        ComCall(18, dwFactory, "WStr", text, "UInt", StrLen(text), "Ptr", textFormat
            , "Float", 100000.0, "Float", 100000.0, "Ptr*", &textLayout := 0)
        try
        {
            ; IDWriteTextLayout::GetMetrics (vtable 60) -> DWRITE_TEXT_METRICS
            metrics := Buffer(36, 0)
            ComCall(60, textLayout, "Ptr", metrics)
            return {width: NumGet(metrics, 8, "Float")    ; width (no trailing whitespace)
                , height: NumGet(metrics, 16, "Float")    ; height
                , lines: NumGet(metrics, 32, "UInt")}     ; lineCount
        }
        finally
            ObjRelease(textLayout)
    }
    finally
        ObjRelease(textFormat)
}

; Function to compute the overlay window rect so the full banana track is centered on
; (anchorX, anchorY). The track is drawn left-aligned at (x + pad, y + pad), so its center
; is x + w/2, which is anchorX to within half a pixel. Single source of truth for layout.
ComputeOverlayRect(anchorX, anchorY, trackW, trackH, scale)
{
    pad := Ceil(10 * scale)  ; room for the drop shadow's blur and offset
    w := Ceil(trackW) + 2 * pad
    h := Ceil(trackH) + 2 * pad
    return {x: anchorX - w // 2, y: anchorY - h // 2, w: w, h: h, pad: pad}
}

; Function to (re)create the device-dependent Direct2D render target and brush
CreateEmojiRenderTarget()
{
    global emojiRenderer
    r := emojiRenderer

    ; D2D1_RENDER_TARGET_PROPERTIES
    props := Buffer(28, 0)
    NumPut("Int", 0, props, 0)      ; D2D1_RENDER_TARGET_TYPE_DEFAULT
    NumPut("Int", 87, props, 4)     ; DXGI_FORMAT_B8G8R8A8_UNORM
    NumPut("Int", 1, props, 8)      ; D2D1_ALPHA_MODE_PREMULTIPLIED
    NumPut("Float", 96, props, 12)  ; dpiX (96 => 1 unit = 1 pixel)
    NumPut("Float", 96, props, 16)  ; dpiY

    ; ID2D1Factory::CreateDCRenderTarget (vtable 16)
    ComCall(16, r.d2dFactory, "Ptr", props, "Ptr*", &target := 0)
    r.target := target

    ; ID2D1RenderTarget::SetTextAntialiasMode(GRAYSCALE) (vtable 34) - ClearType can't do alpha
    ComCall(34, target, "Int", 2, "Int")

    ; ID2D1RenderTarget::CreateSolidColorBrush (vtable 8) - required by DrawText;
    ; color emoji layers supply their own colors
    color := Buffer(16)
    NumPut("Float", 1.0, "Float", 1.0, "Float", 0.0, "Float", 1.0, color)
    ComCall(8, target, "Ptr", color, "Ptr", 0, "Ptr*", &brush := 0)
    r.brush := brush
}

; Function to draw the banana string and push it to the layered window
RenderBananas(text, anchorX, anchorY, scale)
{
    global emojiRenderer, volumeGUI

    if (!emojiRenderer)
        InitEmojiRenderer(scale)
    r := emojiRenderer
    if (!r.target)
        CreateEmojiRenderTarget()
    scale := r.scale  ; the DIB and track were sized for this scale

    ; Place the window so the full banana track is centered on the anchor
    rect := ComputeOverlayRect(anchorX, anchorY, r.trackW, r.trackH, scale)
    if (!A_IsCompiled && Abs(rect.x + rect.pad + r.trackW / 2 - anchorX) > 1)
        MsgBox("Banana track is off-center: center "
            . (rect.x + rect.pad + r.trackW / 2) . " vs anchor " . anchorX, "Bananacci layout", "Icon!")

    ; ID2D1DCRenderTarget::BindDC (vtable 57)
    rc := Buffer(16, 0)
    NumPut("Int", r.width, rc, 8)
    NumPut("Int", r.height, rc, 12)
    ComCall(57, r.target, "Ptr", r.memDC, "Ptr", rc)

    ; Shadow resources need the bound target's size, so create them after BindDC
    if (!r.shadowReady)
        CreateShadowResources(scale)

    ; Text layout box: exactly the measured track, inset by the shadow padding
    ; (+1 px of width so rounding can never push the last banana onto a clipped edge)
    layout := Buffer(16)
    NumPut("Float", rect.pad, "Float", rect.pad
        , "Float", rect.pad + r.trackW + 1, "Float", rect.pad + r.trackH, layout)
    clear := Buffer(16, 0)  ; fully transparent

    if (r.shadowImg)
    {
        ; 1) Draw the color bananas into an off-screen bitmap
        hr := DrawBananaText(r.bananaRT, text, layout, clear)

        ; 2) Composite: blurred shadow (offset down), then the bananas on top
        offset := Buffer(8)
        NumPut("Float", 0, "Float", 1.5 * scale, offset)
        ComCall(48, r.target, "Int")                                   ; BeginDraw
        ComCall(47, r.target, "Ptr", clear, "Int")                     ; Clear
        ComCall(83, r.dc, "Ptr", r.shadowImg, "Ptr", offset, "Ptr", 0  ; ID2D1DeviceContext::DrawImage
            , "Int", 1     ; D2D1_INTERPOLATION_MODE_LINEAR
            , "Int", 0     ; D2D1_COMPOSITE_MODE_SOURCE_OVER
            , "Int")
        ComCall(26, r.target, "Ptr", r.bananaBmp, "Ptr", 0             ; DrawBitmap (1:1)
            , "Float", 1.0, "Int", 0, "Ptr", 0, "Int")
        hr2 := ComCall(49, r.target, "Ptr", 0, "Ptr", 0, "Int")        ; EndDraw
        hr := hr < 0 ? hr : hr2
    }
    else
    {
        ; No shadow support (pre-Windows 8): draw the bananas directly
        hr := DrawBananaText(r.target, text, layout, clear)
    }

    if (hr < 0)
    {
        ; e.g. D2DERR_RECREATE_TARGET - drop device resources, rebuild on next draw
        ReleaseEmojiRenderTarget()
        return
    }

    ; Composite the premultiplied-alpha bitmap onto the screen
    ptDst := Buffer(8), size := Buffer(8), ptSrc := Buffer(8, 0)
    NumPut("Int", rect.x, "Int", rect.y, ptDst)
    NumPut("Int", r.width, "Int", r.height, size)
    blend := Buffer(4)
    NumPut("UChar", 0, "UChar", 0, "UChar", 255, "UChar", 1, blend)  ; AC_SRC_OVER, alpha 255, AC_SRC_ALPHA
    DllCall("user32\UpdateLayeredWindow", "Ptr", volumeGUI.Hwnd, "Ptr", 0, "Ptr", ptDst, "Ptr", size
        , "Ptr", r.memDC, "Ptr", ptSrc, "UInt", 0, "Ptr", blend, "UInt", 2)  ; ULW_ALPHA
}

; Function to draw the banana string into a render target; returns EndDraw's HRESULT
DrawBananaText(target, text, layout, clear)
{
    global emojiRenderer
    ComCall(48, target, "Int")                         ; BeginDraw
    ComCall(47, target, "Ptr", clear, "Int")           ; Clear
    ComCall(27, target                                 ; DrawText
        , "WStr", text, "UInt", StrLen(text)
        , "Ptr", emojiRenderer.textFormat, "Ptr", layout, "Ptr", emojiRenderer.brush
        , "Int", 4    ; D2D1_DRAW_TEXT_OPTIONS_ENABLE_COLOR_FONT
        , "Int", 0    ; DWRITE_MEASURING_MODE_NATURAL
        , "Int")
    return ComCall(49, target, "Ptr", 0, "Ptr", 0, "Int")  ; EndDraw
}

; Function to create the off-screen banana bitmap and the Direct2D shadow effect.
; Needs ID2D1DeviceContext (Windows 8+); if unavailable the shadow is skipped.
CreateShadowResources(scale)
{
    global emojiRenderer
    r := emojiRenderer
    r.shadowReady := true

    try
    {
        ; QueryInterface the render target for ID2D1DeviceContext
        iid := Buffer(16)
        DllCall("ole32\IIDFromString", "WStr", "{e8f7fe7a-191c-466d-ad95-975678bda998}", "Ptr", iid)
        ComCall(0, r.target, "Ptr", iid, "Ptr*", &dc := 0)
        r.dc := dc

        ; Off-screen render target the same size as the window (CreateCompatibleRenderTarget, vtable 12)
        ComCall(12, r.target, "Ptr", 0, "Ptr", 0, "Ptr", 0, "Int", 0, "Ptr*", &brt := 0)
        r.bananaRT := brt
        ComCall(34, brt, "Int", 2, "Int")                  ; SetTextAntialiasMode(GRAYSCALE)
        ComCall(57, brt, "Ptr*", &bmp := 0)                ; ID2D1BitmapRenderTarget::GetBitmap
        r.bananaBmp := bmp

        ; Shadow effect (CreateEffect, vtable 63)
        clsid := Buffer(16)
        DllCall("ole32\IIDFromString", "WStr", "{C67EA361-1863-4e69-89DB-695D3E9A5B6B}", "Ptr", clsid)
        ComCall(63, dc, "Ptr", clsid, "Ptr*", &fx := 0)
        r.shadowFx := fx

        ; Very subtle: small blur, low-opacity black
        blur := Buffer(4)
        NumPut("Float", 2.5 * scale, blur)
        ComCall(9, fx, "UInt", 0, "Int", 5, "Ptr", blur, "UInt", 4)    ; SetValue(BLUR_STANDARD_DEVIATION, FLOAT)
        shadowColor := Buffer(16)
        NumPut("Float", 0, "Float", 0, "Float", 0, "Float", 0.3, shadowColor)
        ComCall(9, fx, "UInt", 1, "Int", 8, "Ptr", shadowColor, "UInt", 16)  ; SetValue(COLOR, VECTOR4)

        ComCall(14, fx, "UInt", 0, "Ptr", bmp, "Int", 1, "Int")        ; SetInput(0, bananaBmp)
        ComCall(18, fx, "Ptr*", &img := 0, "Int")                      ; GetOutput
        r.shadowImg := img
    }
    catch
    {
        ReleaseShadowResources()
        r.shadowReady := true  ; don't retry every frame
    }
}

; Function to release the shadow resources
ReleaseShadowResources()
{
    global emojiRenderer
    r := emojiRenderer
    for name in ["shadowImg", "shadowFx", "bananaBmp", "bananaRT", "dc"]
    {
        if (r.%name%)
            ObjRelease(r.%name%), r.%name% := 0
    }
    r.shadowReady := false
}

; Function to release the device-dependent Direct2D resources
ReleaseEmojiRenderTarget()
{
    global emojiRenderer
    r := emojiRenderer
    ReleaseShadowResources()
    if (r.brush)
        ObjRelease(r.brush), r.brush := 0
    if (r.target)
        ObjRelease(r.target), r.target := 0
}

; Function to free all renderer resources on exit
ReleaseEmojiRenderer(*)
{
    global emojiRenderer
    r := emojiRenderer
    if (!r)
        return
    ReleaseEmojiRenderTarget()
    if (r.textFormat)
        ObjRelease(r.textFormat)
    if (r.dwFactory)
        ObjRelease(r.dwFactory)
    if (r.d2dFactory)
        ObjRelease(r.d2dFactory)
    if (r.memDC)
    {
        DllCall("gdi32\SelectObject", "Ptr", r.memDC, "Ptr", r.oldBmp)
        DllCall("gdi32\DeleteObject", "Ptr", r.dib)
        DllCall("gdi32\DeleteDC", "Ptr", r.memDC)
    }
    emojiRenderer := ""
}

; ========================================
; CUSTOM EMOJI + SETTINGS
; ========================================

; Function to switch the overlay to another emoji. The renderer's track size, bitmaps
; and window size all depend on the emoji's width, so they're dropped and rebuilt
; lazily by the next ShowVolumeGUI. With preview, shows a full row of the new emoji.
SetOverlayEmoji(emoji, preview := true)
{
    global OVERLAY_EMOJI
    if (emoji !== OVERLAY_EMOJI)
    {
        OVERLAY_EMOJI := emoji
        DestroyVolumeGUI()
        ReleaseEmojiRenderer()
    }
    if (preview)
        ShowVolumeIndicator(100)  ; display only; the volume itself isn't touched
}

; Function to check that text is a single emoji that will lay out cleanly in the overlay.
; Returns "" if it's fine, else a message for the user.
ValidateEmoji(text)
{
    global DEFAULT_EMOJI
    text := Trim(text)
    if (text = "")
        return "Enter an emoji."
    if (StrLen(text) > 32 || RegExMatch(text, "[A-Za-z\s]"))
        return "Please choose a single emoji (not text)."

    dwFactory := CreateDWriteFactory()
    try
    {
        fontPx := BananaFontPx(1)
        one := MeasureBananaTrack(dwFactory, fontPx, 1, text)
        banana := MeasureBananaTrack(dwFactory, fontPx, 1, DEFAULT_EMOJI)
    }
    finally
        ObjRelease(dwFactory)

    if (one.lines != 1 || one.width <= 0)
        return "That doesn't display as an emoji."
    if (one.width > banana.width * 1.5)
        return "Please choose a single emoji."
    return ""
}

; Function to load the saved emoji (falls back to the default if missing or unusable)
LoadSettings(path := "")
{
    global OVERLAY_EMOJI, DEFAULT_EMOJI, SETTINGS_FILE
    if (path = "")
        path := SETTINGS_FILE
    try
        emoji := Trim(IniRead(path, "Overlay", "Emoji", DEFAULT_EMOJI))
    catch
        emoji := DEFAULT_EMOJI
    OVERLAY_EMOJI := ValidateEmoji(emoji) = "" ? emoji : DEFAULT_EMOJI
    return OVERLAY_EMOJI
}

; Function to save the current emoji. The INI is created as UTF-16 so the Windows
; profile API keeps emoji intact (an ANSI INI would turn them into "?").
SaveSettings(path := "")
{
    global OVERLAY_EMOJI, SETTINGS_FILE
    if (path = "")
        path := SETTINGS_FILE
    SplitPath(path, , &dir)
    DirCreate(dir)
    if (!FileExist(path))
        FileAppend("[Overlay]`n", path, "UTF-16")
    IniWrite(OVERLAY_EMOJI, path, "Overlay", "Emoji")
}

; Function to open the Settings window (tray icon > Settings..., or double-click the icon)
ShowSettings(*)
{
    global settingsGui, settingsOpenEmoji, settingsBoxText, OVERLAY_EMOJI, DEFAULT_EMOJI, APP_NAME
    if (settingsGui)
    {
        settingsGui.Show()  ; already open: bring it to the front
        return
    }
    settingsOpenEmoji := OVERLAY_EMOJI  ; Undo goes back to this
    settingsBoxText := OVERLAY_EMOJI

    presets := ["🍌", "🔥", "🎵", "⭐", "❤️", "🐱", "🍕", "🚀"]
    btnW := 40, gap := 4
    rowW := presets.Length * btnW + (presets.Length - 1) * gap

    g := Gui("+AlwaysOnTop -MinimizeBox -MaximizeBox", APP_NAME . " Settings")
    g.MarginX := 16, g.MarginY := 14

    g.SetFont("s10", "Segoe UI")
    g.Add("Text", "xm", "Volume emoji")
    g.SetFont("s20", "Segoe UI Emoji")
    g.Add("Edit", "xm y+6 w90 Center vEmoji", OVERLAY_EMOJI)
        .OnEvent("Change", SettingsEmojiTyped)
    g.SetFont("s10", "Segoe UI")
    g.Add("Button", "x+8 yp hp w150", "Open emoji picker...").OnEvent("Click", OpenEmojiPicker)

    g.SetFont("s14", "Segoe UI Emoji")
    for i, preset in presets
        g.Add("Button", (i = 1 ? "xm y+10" : "x+" . gap . " yp") . " w" . btnW . " h" . btnW, preset)
            .OnEvent("Click", (btn, *) => SetSettingsEmoji(btn.Text))

    g.SetFont("s9", "Segoe UI")
    g.Add("Text", "xm y+10 cGray", "Tip: Win + . also opens the picker while the box is selected.")
    g.Add("Text", "xm y+4 w" . rowW . " cRed vError")

    ; No Save/Cancel: every valid pick applies and is saved right away.
    ; Undo puts back whatever was set when this window opened.
    g.SetFont("s10", "Segoe UI")
    g.Add("Button", "xm y+8 w110", "Reset to " . DEFAULT_EMOJI)
        .OnEvent("Click", (*) => SetSettingsEmoji(DEFAULT_EMOJI))
    g.Add("Button", "x" . (16 + rowW - 110) . " yp w110 Disabled vUndo", "Undo changes")
        .OnEvent("Click", (*) => SetSettingsEmoji(settingsOpenEmoji))

    g.OnEvent("Close", CloseSettings)
    g.OnEvent("Escape", CloseSettings)
    settingsGui := g
    g.Show()
}

; Function to put an emoji in the Settings box (preset buttons, Reset, Undo) and apply it
SetSettingsEmoji(emoji)
{
    global settingsGui, settingsBoxText
    settingsBoxText := emoji
    settingsGui["Emoji"].Value := emoji
    ApplySettingsEmoji()
}

; Function called whenever the emoji box changes (typing, pasting, the emoji panel):
; tidies it down to one emoji, then applies it once typing pauses
SettingsEmojiTyped(*)
{
    TidySettingsEmojiBox()
    SetTimer(ApplySettingsEmoji, -250)
}

; Function to keep the emoji box to a single emoji. Whatever was typed, picked or pasted
; last wins, so clicking several emoji in the Windows emoji panel just swaps between them.
TidySettingsEmojiBox()
{
    global settingsGui, settingsBoxText
    box := settingsGui["Emoji"]
    text := box.Value
    if (text == settingsBoxText)
        return

    ; Work out what was just added: the box minus the emoji it held before, whether
    ; the new text went after it (the usual case) or in front of it
    prev := settingsBoxText
    added := text
    if (prev != "" && StrLen(text) > StrLen(prev))
    {
        if (SubStr(text, 1, StrLen(prev)) == prev)
            added := SubStr(text, StrLen(prev) + 1)
        else if (SubStr(text, -StrLen(prev)) == prev)
            added := SubStr(text, 1, StrLen(text) - StrLen(prev))
    }
    added := Trim(added)
    if (added = "" && StrLen(text) > StrLen(prev))
        one := prev  ; only whitespace was typed: keep what was there
    else
        one := LastEmoji(added)

    settingsBoxText := one
    if (one !== text)
    {
        box.Value := one
        SendMessage(0xB1, StrLen(one), StrLen(one), box)  ; EM_SETSEL: caret after it
    }
}

; Function to get the last whole emoji (or character) in some text
LastEmoji(text)
{
    global EMOJI_CLUSTER
    return RegExMatch(text, EMOJI_CLUSTER . "$", &m) ? m[0] : text
}

; Function called by the "Open emoji picker..." button: opens the Windows emoji panel
; (Win + .) on the emoji box with its contents selected, so the pick replaces them
OpenEmojiPicker(*)
{
    global settingsGui
    box := settingsGui["Emoji"]
    box.Focus()
    SendMessage(0xB1, 0, -1, box)  ; EM_SETSEL: select all
    Send("#.")
}

; Function to apply the emoji in the Settings box: shows it on the real overlay and saves
; it straight away (called directly, or by a debounced timer while typing)
ApplySettingsEmoji()
{
    global settingsGui, settingsOpenEmoji, OVERLAY_EMOJI
    SetTimer(ApplySettingsEmoji, 0)
    if (!settingsGui)
        return
    emoji := Trim(settingsGui["Emoji"].Value)
    err := ValidateEmoji(emoji)
    if (err = "" && emoji !== OVERLAY_EMOJI)  ; unchanged: no preview flash, no rewrite
    {
        SetOverlayEmoji(emoji)
        try
            SaveSettings()
        catch as e
            err := "Couldn't save: " . e.Message
    }
    settingsGui["Error"].Value := err
    settingsGui["Undo"].Enabled := (OVERLAY_EMOJI !== settingsOpenEmoji)
}

; Function to close the Settings window (close button or Esc). A pick typed in the last
; moment is applied first; anything invalid is dropped and the last good emoji stays.
CloseSettings(*)
{
    global settingsGui
    if (!settingsGui)
        return
    ApplySettingsEmoji()
    try
        settingsGui.Destroy()
    settingsGui := ""
}

; ========================================
; COMMAND LINE
; ========================================

; Function to check for a command-line switch such as /installed
HasArg(name)
{
    for arg in A_Args
        if (arg = name)
            return true
    return false
}

; ========================================
; START WITH WINDOWS + TRAY MENU
; ========================================
; Installing, updating and uninstalling are handled by the standard
; BananacciVolume-Setup.exe installer (installer/BananacciVolume.iss).

; Function to check whether the app starts at sign-in
IsStartupEnabled()
{
    global STARTUP_LNK
    return FileExist(STARTUP_LNK) != ""
}

; Function to turn start-at-sign-in on or off (a shortcut in the user's Startup folder,
; the same one the installer creates). Only ever changed by the user's own click.
SetStartup(enable)
{
    global STARTUP_LNK
    if (enable)
        FileCreateShortcut(A_ScriptFullPath, STARTUP_LNK, A_ScriptDir)
    else
        try FileDelete(STARTUP_LNK)
}

; Function to build the tray icon's right-click menu
SetupTrayMenu()
{
    global APP_NAME, APP_VERSION
    A_IconTip := APP_NAME
    tray := A_TrayMenu
    tray.Delete()  ; replace AutoHotkey's default items

    tray.Add(APP_NAME . " " . APP_VERSION, (*) => 0)
    tray.Disable("1&")
    tray.Add()
    tray.Add("Settings...", ShowSettings)
    tray.Default := "Settings..."  ; double-clicking the tray icon opens Settings
    tray.Add("Start with Windows", ToggleStartup)
    if (IsStartupEnabled())
        tray.Check("Start with Windows")
    if (FileExist(UninstallerPath()))
        tray.Add("Uninstall...", (*) => Run('"' . UninstallerPath() . '"'))
    tray.Add()
    tray.Add("Exit", (*) => ExitApp())
}

; Function returning the path of the installer's uninstaller next to the exe
UninstallerPath()
{
    return A_ScriptDir . "\unins000.exe"
}

; Function called by the tray menu's "Start with Windows" item
ToggleStartup(itemName, *)
{
    enable := !IsStartupEnabled()
    SetStartup(enable)
    if (enable)
        A_TrayMenu.Check(itemName)
    else
        A_TrayMenu.Uncheck(itemName)
}

; ========================================
; LAYOUT SELF-TEST  (BananacciVolume /selftest; run in CI)
; ========================================

; Function to check that the full emoji track is centered on screen across emoji, sizes,
; DPIs, screen widths and taskbar states (shown or auto-hidden); that emoji validation
; accepts real emoji and rejects text; and that the saved emoji survives the settings file.
; Writes results to stdout; returns 0 if all pass, else 1.
RunSelfTest()
{
    global VOLUME_LEVELS, BANANA_SIZE, OVERLAY_GAP, OVERLAY_EMOJI, SETTINGS_FILE, settingsGui, settingsOpenEmoji, settingsBoxText
    bananas := VOLUME_LEVELS.Length - 1
    failures := 0, checked := 0, skipped := 0
    report := ""

    ; --- Emoji validation ---
    for emoji in ["🍌", "🔥", "❤️", "👍🏽", "🏳️‍🌈", " 🍕 "]
    {
        checked++
        if ((err := ValidateEmoji(emoji)) != "")
            failures++, report .= Format("FAIL ValidateEmoji should accept [{}]: {}`n", emoji, err)
    }
    for text in ["", "   ", "hello", "🍌🍌🍌", "🍌 🍌", "a🍌"]
    {
        checked++
        if (ValidateEmoji(text) = "")
            failures++, report .= Format("FAIL ValidateEmoji should reject [{}]`n", text)
    }

    ; --- Settings file round trip (a multi-codepoint emoji must come back intact) ---
    savedEmoji := OVERLAY_EMOJI
    iniPath := A_Temp . "\bananacci-selftest-" . A_TickCount . "\settings.ini"
    try
    {
        OVERLAY_EMOJI := "🏳️‍🌈"
        SaveSettings(iniPath)
        OVERLAY_EMOJI := ""
        loaded := LoadSettings(iniPath)
        checked++
        if (loaded !== "🏳️‍🌈")
            failures++, report .= Format("FAIL settings round trip: saved [🏳️‍🌈], loaded [{}]`n", loaded)
    }
    catch as e
        failures++, report .= "FAIL settings round trip: " . e.Message . "`n"
    finally
    {
        OVERLAY_EMOJI := savedEmoji
        SplitPath(iniPath, , &iniDir)
        try DirDelete(iniDir, true)
    }

    ; --- Settings window: picks apply + save at once, Undo restores the opening emoji ---
    ; Uses a throwaway settings file so the real one is never touched.
    savedEmoji := OVERLAY_EMOJI, savedFile := SETTINGS_FILE
    SETTINGS_FILE := A_Temp . "\bananacci-selftest-gui-" . A_TickCount . "\settings.ini"
    checks := []  ; [passed, description]
    try
    {
        OVERLAY_EMOJI := "🍌"
        ShowSettings()
        checks.Push([!settingsGui["Undo"].Enabled, "Undo should start disabled"])

        SetSettingsEmoji("🔥")
        got := IniRead(SETTINGS_FILE, "Overlay", "Emoji", "")
        checks.Push([OVERLAY_EMOJI == "🔥" && got == "🔥", "picking 🔥 should apply and save it, got " . OVERLAY_EMOJI . " / " . got])
        checks.Push([settingsGui["Undo"].Enabled, "Undo should be enabled after a change"])

        settingsGui["Emoji"].Value := "hello"
        ApplySettingsEmoji()
        got := IniRead(SETTINGS_FILE, "Overlay", "Emoji", "")
        checks.Push([OVERLAY_EMOJI == "🔥" && got == "🔥", "invalid text must not replace the emoji"])
        checks.Push([settingsGui["Error"].Value != "", "invalid text should show an error"])

        SetSettingsEmoji(settingsOpenEmoji)  ; what the Undo button does
        got := IniRead(SETTINGS_FILE, "Overlay", "Emoji", "")
        checks.Push([OVERLAY_EMOJI == "🍌" && got == "🍌", "Undo should restore and save 🍌, got " . OVERLAY_EMOJI . " / " . got])
        checks.Push([!settingsGui["Undo"].Enabled, "Undo should disable once back at the opening emoji"])

        settingsGui["Emoji"].Value := "⭐"  ; typed; the debounce timer hasn't fired yet
        CloseSettings()
        got := IniRead(SETTINGS_FILE, "Overlay", "Emoji", "")
        checks.Push([settingsGui = "", "closing should destroy the window"])
        checks.Push([OVERLAY_EMOJI == "⭐" && got == "⭐", "a pick typed just before closing should still apply, got " . OVERLAY_EMOJI . " / " . got])

        ShowSettings()
        checks.Push([settingsOpenEmoji == "⭐" && !settingsGui["Undo"].Enabled, "reopening should start a fresh Undo point"])
        CloseSettings()
    }
    catch as e
        checks.Push([false, "threw: " . e.Message])
    finally
    {
        if (settingsGui)
            try settingsGui.Destroy()
        settingsGui := ""
        DestroyVolumeGUI()
        OVERLAY_EMOJI := savedEmoji
        SplitPath(SETTINGS_FILE, , &guiDir)
        try DirDelete(guiDir, true)
        SETTINGS_FILE := savedFile
    }
    for c in checks
    {
        checked++
        if (!c[1])
            failures++, report .= "FAIL settings window: " . c[2] . "`n"
    }

    ; --- Emoji box holds one emoji: the last one typed, picked or pasted wins ---
    for c in [["🍌🔥", "🔥"], ["🍕👍🏽", "👍🏽"], ["🐸❤️", "❤️"], ["⭐🏳️‍🌈", "🏳️‍🌈"], ["🇺🇸🇯🇵", "🇯🇵"]
        , ["🍌👨‍👩‍👧‍👦", "👨‍👩‍👧‍👦"], ["a1️⃣", "1️⃣"], ["🍌🐻‍❄️", "🐻‍❄️"], ["hello", "o"], ["", ""]]
    {
        checked++
        if ((got := LastEmoji(c[1])) !== c[2])
            failures++, report .= Format("FAIL LastEmoji([{}]) = [{}], expected [{}]`n", c[1], got, c[2])
    }
    savedEmoji := OVERLAY_EMOJI, savedFile := SETTINGS_FILE
    SETTINGS_FILE := A_Temp . "\bananacci-selftest-box-" . A_TickCount . "\settings.ini"
    try
    {
        OVERLAY_EMOJI := "🍌"
        ShowSettings()
        ; [box before, box after the edit, expected]: added after, added before, pasted
        ; over a selection, typed text, whitespace, cleared
        for c in [["🍌", "🍌🔥", "🔥"], ["🔥", "🐸🔥", "🐸"], ["🐸", "🍕🍔🌮", "🌮"]
            , ["🌮", "🌮🏳️‍🌈", "🏳️‍🌈"], ["⭐", "⭐x", "x"], ["x", "x ", "x"], ["⭐", "", ""]]
        {
            settingsBoxText := c[1]
            settingsGui["Emoji"].Value := c[2]
            TidySettingsEmojiBox()
            checked++
            if ((got := settingsGui["Emoji"].Value) !== c[3])
                failures++, report .= Format("FAIL emoji box [{}] -> [{}] left [{}], expected [{}]`n", c[1], c[2], got, c[3])
        }
    }
    catch as e
        failures++, report .= "FAIL emoji box: " . e.Message . "`n"
    finally
    {
        SetTimer(ApplySettingsEmoji, 0)
        if (settingsGui)
            try settingsGui.Destroy()
        settingsGui := ""
        DestroyVolumeGUI()
        OVERLAY_EMOJI := savedEmoji
        SplitPath(SETTINGS_FILE, , &boxDir)
        try DirDelete(boxDir, true)
        SETTINGS_FILE := savedFile
    }

    ; --- Layout ---
    dwFactory := CreateDWriteFactory()
    try
    {
        for emoji in ["🍌", "🔥", "❤️", "👍🏽", "🏳️‍🌈"]
        for size in [0.5, 0.8, 1.0, 1.5, BANANA_SIZE]
        {
            for dpi in [96, 120, 144, 192]
            {
                scale := dpi / 96 * size
                fontPx := BananaFontPx(scale)
                track := MeasureBananaTrack(dwFactory, fontPx, , emoji)
                one := MeasureBananaTrack(dwFactory, fontPx, 1, emoji)

                overlayH := ComputeOverlayRect(0, 0, track.width, track.height, scale).h
                gap := Round(OVERLAY_GAP * dpi / 96)
                taskbarH := Round(48 * dpi / 96)

                for screenW in [1280, 1920, 2560, 3840]
                {
                    screenH := screenW * 9 // 16
                    shownAnchor := ComputeAnchorY(screenH - taskbarH, overlayH, dpi)
                    hiddenAnchor := ComputeAnchorY(screenH - 2, overlayH, dpi)  ; auto-hide leaves ~2 px

                    for taskbar in ["shown", "hidden"]
                    {
                        label := Format("emoji={} size={} dpi={} screen={}x{} taskbar={}", emoji, size, dpi, screenW, screenH, taskbar)

                        ; Same anchor formulas as ShowVolumeGUI / OverlayTargetAnchorY
                        xPos := screenW // 2
                        visibleTop := taskbar = "shown" ? screenH - taskbarH : screenH - 2
                        yPos := ComputeAnchorY(visibleTop, overlayH, dpi)
                        rect := ComputeOverlayRect(xPos, yPos, track.width, track.height, scale)
                        if (rect.w > screenW)
                        {
                            skipped++  ; too big for this screen at all; not a centering question
                            continue
                        }
                        checked++

                        errs := []
                        if (rect.y + rect.h != visibleTop - gap)
                            errs.Push(Format("overlay bottom {} != visible top {} - gap {}", rect.y + rect.h, visibleTop, gap))
                        if (hiddenAnchor - shownAnchor != taskbarH - 2)
                            errs.Push(Format("hiding the taskbar moves the overlay {} px, expected {}", hiddenAnchor - shownAnchor, taskbarH - 2))
                        trackCenter := rect.x + rect.pad + track.width / 2
                        if (Abs(trackCenter - screenW / 2) > 1)
                            errs.Push(Format("track center {:.2f} != screen center {}", trackCenter, screenW / 2))
                        if (rect.x < 0 || rect.x + rect.w > screenW)
                            errs.Push(Format("overlay x={} w={} leaves the screen", rect.x, rect.w))
                        if (rect.y < 0 || rect.y + rect.h > screenH)
                            errs.Push(Format("overlay y={} h={} leaves the screen", rect.y, rect.h))
                        if (track.lines != 1 || track.width <= 0)
                            errs.Push(Format("track measured as {} line(s), width {:.2f}", track.lines, track.width))
                        if (Abs(track.width - bananas * one.width) > bananas * 0.5)
                            errs.Push(Format("track width {:.2f} != {} x banana width {:.2f}", track.width, bananas, one.width))

                        for err in errs
                            report .= "FAIL " . label . ": " . err . "`n"
                        if (errs.Length)
                            failures++
                    }
                }
            }
        }
    }
    finally
        ObjRelease(dwFactory)

    report .= Format("Self-test: {} checked, {} failed, {} skipped (overlay wider than screen)`n"
        , checked, failures, skipped)
    FileAppend(report, "*", "UTF-8")
    return (failures || !checked) ? 1 : 0
}

; ========================================
; INITIALIZATION
; ========================================

if (HasArg("/selftest"))
    ExitApp(RunSelfTest())

LoadSettings()
SetupTrayMenu()

if (HasArg("/installed"))
    TrayTip("Installed! " . APP_NAME . " will start with Windows.`nRight-click the tray icon for options.", APP_NAME)
else if (HasArg("/updated"))
    TrayTip("Updated to " . APP_VERSION . ".", APP_NAME)

; Show current volume as bananas on startup
ShowCurrentVolumeOnStartup()

; Function to show current volume as bananas when script starts
ShowCurrentVolumeOnStartup()
{
    ; Get current system volume
    currentVolume := SoundGetVolume()
    
    ; Show the volume indicator with current volume
    ShowVolumeIndicator(currentVolume)
}
