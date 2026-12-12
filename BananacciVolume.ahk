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

; App identity and install locations (per-user, no admin rights needed)
global APP_NAME := "Bananacci Volume"
global APP_VERSION := "dev"  ; replaced with the tag version by the release build
global EXE_NAME := "BananacciVolume.exe"
global INSTALL_DIR := EnvGet("LOCALAPPDATA") . "\Programs\Bananacci Volume"
global INSTALL_EXE := INSTALL_DIR . "\" . EXE_NAME
global STARTUP_LNK := A_Startup . "\Bananacci Volume.lnk"
global START_MENU_LNK := A_Programs . "\Bananacci Volume.lnk"
global UNINSTALL_KEY := "HKCU\Software\Microsoft\Windows\CurrentVersion\Uninstall\BananacciVolume"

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
    global VOLUME_LEVELS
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
        filledPart .= "🍌"
    
    Loop emptyBars
        emptyPart .= " "
    
    visualBar := filledPart . emptyPart
    
    ; Calculate position: center horizontally, 95% down vertically
    xPos := A_ScreenWidth // 2  ; Center horizontally
    yPos := Round(A_ScreenHeight * 0.95)  ; 95% down the screen
    
    ; Show custom GUI
    ShowVolumeGUI(visualBar, xPos, yPos)
}

; Function to show custom volume GUI with full-color bananas
; Uses a per-pixel-alpha layered window painted by Direct2D/DirectWrite, which
; (unlike the classic GDI Text control) can render color emoji fonts.
ShowVolumeGUI(visualBar, xPos, yPos)
{
    global volumeGUI

    ; Overlay geometry (same visual footprint as the original 910x100 GUI)
    scale := A_ScreenDPI / 96
    winX := xPos - 550
    winY := yPos - 50

    ; Create GUI if it doesn't exist
    if (!volumeGUI)
    {
        volumeGUI := Gui()
        ; E0x20 = click-through, E0x80000 = layered window (per-pixel alpha)
        volumeGUI.Opt("+AlwaysOnTop -Caption +ToolWindow +E0x20 +E0x80000")
        volumeGUI.Show("x" . winX . " y" . winY . " NoActivate")
    }

    ; Paint the bananas (also positions and sizes the window)
    RenderBananas(visualBar, winX, winY, scale)

    ; Reset timer to destroy GUI after 1.5 seconds (restart on each key press)
    SetTimer(DestroyVolumeGUI, 0)  ; Stop any existing timer first
    SetTimer(DestroyVolumeGUI, -1500)  ; Start new timer
}

; Function to destroy volume GUI
DestroyVolumeGUI()
{
    global volumeGUI
    try
        volumeGUI.Destroy()
    volumeGUI := ""
}

; ========================================
; COLOR EMOJI RENDERER (Direct2D + DirectWrite)
; ========================================

; Function to lazily create the Direct2D/DirectWrite resources
InitEmojiRenderer(scale)
{
    global emojiRenderer

    r := {d2dFactory: 0, dwFactory: 0, textFormat: 0, target: 0, brush: 0
        , memDC: 0, dib: 0, oldBmp: 0, width: 0, height: 0, scale: scale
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

    iidDW := Buffer(16)
    DllCall("ole32\IIDFromString", "WStr", "{b859ee5a-d838-4b5b-a2e8-1adc7d93db48}", "Ptr", iidDW)
    DllCall("dwrite\DWriteCreateFactory", "Int", 0, "Ptr", iidDW, "Ptr*", &dwFactory := 0, "HRESULT")
    r.dwFactory := dwFactory

    ; --- Text format: Segoe UI Emoji, 36pt (converted to pixels for this DPI) ---
    ; IDWriteFactory::CreateTextFormat (vtable 15)
    fontPx := 36 * A_ScreenDPI / 72
    ComCall(15, dwFactory, "WStr", "Segoe UI Emoji", "Ptr", 0
        , "Int", 400   ; DWRITE_FONT_WEIGHT_NORMAL
        , "Int", 0     ; DWRITE_FONT_STYLE_NORMAL
        , "Int", 5     ; DWRITE_FONT_STRETCH_NORMAL
        , "Float", fontPx, "WStr", "en-us", "Ptr*", &textFormat := 0)
    r.textFormat := textFormat
    ComCall(5, textFormat, "Int", 1)  ; IDWriteTextFormat::SetWordWrapping(NO_WRAP)
    ComCall(4, textFormat, "Int", 2)  ; IDWriteTextFormat::SetParagraphAlignment(CENTER)

    ; --- Off-screen 32bpp premultiplied-alpha DIB the window is painted from ---
    r.width := Round(910 * scale)
    r.height := Round(100 * scale)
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
    OnExit(ReleaseEmojiRenderer)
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
RenderBananas(text, winX, winY, scale)
{
    global emojiRenderer, volumeGUI

    if (!emojiRenderer)
        InitEmojiRenderer(scale)
    r := emojiRenderer
    if (!r.target)
        CreateEmojiRenderTarget()

    ; ID2D1DCRenderTarget::BindDC (vtable 57)
    rc := Buffer(16, 0)
    NumPut("Int", r.width, rc, 8)
    NumPut("Int", r.height, rc, 12)
    ComCall(57, r.target, "Ptr", r.memDC, "Ptr", rc)

    ; Shadow resources need the bound target's size, so create them after BindDC
    if (!r.shadowReady)
        CreateShadowResources(scale)

    ; Text layout box (matches the original x5 y5 w900 h90 Text control)
    layout := Buffer(16)
    NumPut("Float", 5 * scale, "Float", 5 * scale, "Float", 905 * scale, "Float", 95 * scale, layout)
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
    NumPut("Int", winX, "Int", winY, ptDst)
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
; INSTALL / UNINSTALL
; ========================================

; Function to check whether this copy is the installed one
IsRunningInstalled()
{
    global INSTALL_EXE
    return (A_ScriptFullPath = INSTALL_EXE)  ; case-insensitive
}

; Function to check for a command-line switch such as /installed
HasArg(name)
{
    for arg in A_Args
        if (arg = name)
            return true
    return false
}

; Function to install (or update) this exe into the per-user install folder and
; relaunch from there. Runs when the downloaded exe is opened from anywhere else.
InstallAndRelaunch()
{
    global APP_NAME, INSTALL_DIR, INSTALL_EXE, START_MENU_LNK

    firstInstall := !FileExist(INSTALL_EXE)

    ; Stop any running copy (installed or an older manual setup) so it can be replaced
    CloseOtherInstances()

    ; Copy ourselves into place (retry briefly in case the old exe is still unlocking)
    copied := false
    try DirCreate(INSTALL_DIR)
    Loop 20
    {
        try
        {
            FileCopy(A_ScriptFullPath, INSTALL_EXE, true)
            copied := true
            break
        }
        Sleep(250)
    }
    if (!copied)
    {
        MsgBox("Couldn't install " . APP_NAME . " to:`n" . INSTALL_DIR, APP_NAME, "IconX")
        ExitApp()
    }

    ; Drop the "downloaded from the internet" mark so Windows doesn't warn on every launch
    DllCall("DeleteFileW", "Str", INSTALL_EXE . ":Zone.Identifier")

    FileCreateShortcut(INSTALL_EXE, START_MENU_LNK, INSTALL_DIR, , "Banana volume control")
    RemoveLegacyStartupShortcuts()
    if (firstInstall)
        SetStartup(true, INSTALL_EXE)  ; default on for new installs; toggle from the tray menu
    WriteUninstallEntry()

    Run('"' . INSTALL_EXE . '" ' . (firstInstall ? "/installed" : "/updated"), INSTALL_DIR)
    ExitApp()
}

; Function to close every other running Bananacci process
CloseOtherInstances()
{
    global EXE_NAME
    myPid := DllCall("GetCurrentProcessId")
    try
    {
        query := "SELECT ProcessId FROM Win32_Process WHERE Name='" . EXE_NAME . "'"
        for proc in ComObjGet("winmgmts:").ExecQuery(query)
        {
            if (proc.ProcessId != myPid)
            {
                ProcessClose(proc.ProcessId)
                ProcessWaitClose(proc.ProcessId, 3)
            }
        }
    }
}

; Function to remove hand-made startup shortcuts to an older BananacciVolume.exe,
; so the app doesn't launch twice at sign-in
RemoveLegacyStartupShortcuts()
{
    global EXE_NAME, STARTUP_LNK
    Loop Files, A_Startup . "\*.lnk"
    {
        if (A_LoopFileFullPath = STARTUP_LNK)
            continue
        try
        {
            FileGetShortcut(A_LoopFileFullPath, &target)
            SplitPath(target, &targetName)
            if (targetName = EXE_NAME)
                FileDelete(A_LoopFileFullPath)
        }
    }
}

; Function to register the app under Settings > Apps so it can be uninstalled there
WriteUninstallEntry()
{
    global APP_NAME, APP_VERSION, INSTALL_DIR, INSTALL_EXE, UNINSTALL_KEY
    RegWrite(APP_NAME, "REG_SZ", UNINSTALL_KEY, "DisplayName")
    RegWrite(APP_VERSION, "REG_SZ", UNINSTALL_KEY, "DisplayVersion")
    RegWrite("Bananacci", "REG_SZ", UNINSTALL_KEY, "Publisher")
    RegWrite(INSTALL_EXE, "REG_SZ", UNINSTALL_KEY, "DisplayIcon")
    RegWrite(INSTALL_DIR, "REG_SZ", UNINSTALL_KEY, "InstallLocation")
    RegWrite('"' . INSTALL_EXE . '" /uninstall', "REG_SZ", UNINSTALL_KEY, "UninstallString")
    RegWrite("https://github.com/nicktobolski/bananacci", "REG_SZ", UNINSTALL_KEY, "URLInfoAbout")
    RegWrite(1, "REG_DWORD", UNINSTALL_KEY, "NoModify")
    RegWrite(1, "REG_DWORD", UNINSTALL_KEY, "NoRepair")
    RegWrite(Ceil(FileGetSize(INSTALL_EXE, "K")), "REG_DWORD", UNINSTALL_KEY, "EstimatedSize")
}

; Function to remove the app (from the tray menu or Settings > Apps)
Uninstall(*)
{
    global APP_NAME, INSTALL_DIR, STARTUP_LNK, START_MENU_LNK, UNINSTALL_KEY

    if (MsgBox("Remove " . APP_NAME . " from this PC?", APP_NAME, "YesNo Icon? Default2") != "Yes")
    {
        if (HasArg("/uninstall"))
            ExitApp()  ; launched only to uninstall; nothing else to do
        return
    }

    try FileDelete(STARTUP_LNK)
    try FileDelete(START_MENU_LNK)
    try RegDeleteKey(UNINSTALL_KEY)

    if (IsRunningInstalled())
    {
        ; Can't delete our own exe while running: remove the folder just after we exit.
        ; Run from %TEMP% so cmd's working directory doesn't keep the folder in use.
        Run(A_ComSpec . ' /c ping -n 3 127.0.0.1 >nul & rmdir /s /q "' . INSTALL_DIR . '"', A_Temp, "Hide")
    }
    else if (DirExist(INSTALL_DIR))
    {
        CloseOtherInstances()
        try DirDelete(INSTALL_DIR, true)
    }

    MsgBox(APP_NAME . " has been removed.", APP_NAME, "Iconi")
    ExitApp()
}

; ========================================
; START WITH WINDOWS + TRAY MENU
; ========================================

; Function to check whether the app starts at sign-in
IsStartupEnabled()
{
    global STARTUP_LNK
    return FileExist(STARTUP_LNK) != ""
}

; Function to turn start-at-sign-in on or off (a shortcut in the user's Startup folder)
SetStartup(enable, target := A_ScriptFullPath)
{
    global STARTUP_LNK
    if (enable)
    {
        SplitPath(target, , &targetDir)
        FileCreateShortcut(target, STARTUP_LNK, targetDir)
    }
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
    tray.Add("Start with Windows", ToggleStartup)
    if (IsStartupEnabled())
        tray.Check("Start with Windows")
    if (IsRunningInstalled())
        tray.Add("Uninstall...", Uninstall)
    tray.Add()
    tray.Add("Exit", (*) => ExitApp())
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
; INITIALIZATION
; ========================================

; Handle install / uninstall before anything is shown
if (HasArg("/uninstall"))
    Uninstall()
else if (A_IsCompiled && !IsRunningInstalled() && !HasArg("/portable"))
    InstallAndRelaunch()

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
