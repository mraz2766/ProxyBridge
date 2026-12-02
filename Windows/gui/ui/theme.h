// ui/theme.h - light / dark theme for the GUI (Fluent-style palette).
//
// Unity-build include: pulled into main.c after the colour macros (C_* read the live palette
// g_pal), brush globals (g_br*), the UAH menu structs and the uxtheme ordinal typedefs are
// declared, so this file relies on those already being visible. Not a standalone header.
//
// The theme follows the profile's Theme setting: "system" (default, follows the Windows
// "app mode"), "light" or "dark". ThemeResolve() picks the palette, CreateDarkBrushes() makes
// the brushes from it, and ApplyWindowTheme() themes a window and its child controls to match.
#ifndef PB_UI_THEME_H
#define PB_UI_THEME_H

// Windows 11 DWM attributes (ignored on Windows 10, where the calls simply fail)
#ifndef DWMWA_WINDOW_CORNER_PREFERENCE
#define DWMWA_WINDOW_CORNER_PREFERENCE 33
#endif
#ifndef DWMWA_BORDER_COLOR
#define DWMWA_BORDER_COLOR 34
#endif
#ifndef DWMWA_CAPTION_COLOR
#define DWMWA_CAPTION_COLOR 35
#endif
#ifndef DWMWA_TEXT_COLOR
#define DWMWA_TEXT_COLOR 36
#endif
#define PB_DWMWCP_ROUND 2

static const PBPalette g_palLight = {
    RGB(0xF3, 0xF3, 0xF3),   // bg       window (Mica-like neutral)
    RGB(0xFF, 0xFF, 0xFF),   // panel    cards, lists, log surface
    RGB(0x1A, 0x1A, 0x1A),   // text
    RGB(0x5F, 0x5F, 0x5F),   // dim      secondary text
    RGB(0xF3, 0xF3, 0xF3),   // tab      inactive tab = window
    RGB(0xF3, 0xF3, 0xF3),   // tabSel   selected tab (underline marks it)
    RGB(0xEA, 0xEA, 0xEA),   // tabHot
    RGB(0x00, 0x5F, 0xB8),   // accent   Windows 11 default blue (light)
    RGB(0xF3, 0xF3, 0xF3),   // menu     menu bar = window
    RGB(0xE6, 0xE6, 0xE6),   // menuHot
    RGB(0xE0, 0xE0, 0xE0),   // line     hairline borders
    RGB(0x9D, 0x5D, 0x00),   // warn
    RGB(0x0F, 0x7B, 0x0F),   // ok
    RGB(0xF9, 0xF9, 0xF9),   // field    input fill
};

static const PBPalette g_palDark = {
    RGB(0x20, 0x20, 0x20),
    RGB(0x2B, 0x2B, 0x2B),
    RGB(0xF0, 0xF0, 0xF0),
    RGB(0xA0, 0xA0, 0xA0),
    RGB(0x20, 0x20, 0x20),
    RGB(0x20, 0x20, 0x20),
    RGB(0x2D, 0x2D, 0x2D),
    RGB(0x60, 0xCD, 0xFF),   // accent   Windows 11 default blue (dark)
    RGB(0x20, 0x20, 0x20),
    RGB(0x33, 0x33, 0x33),
    RGB(0x3A, 0x3A, 0x3A),
    RGB(0xFC, 0xE1, 0x00),
    RGB(0x6C, 0xCB, 0x5F),
    RGB(0x2D, 0x2D, 0x2D),
};

// TRUE when Windows is set to dark "app mode" (Settings > Personalization > Colors)
static BOOL SystemPrefersDark(void)
{
    DWORD v = 1, n = sizeof(v);
    if (RegGetValueW(HKEY_CURRENT_USER, L"Software\\Microsoft\\Windows\\CurrentVersion\\Themes\\Personalize",
                     L"AppsUseLightTheme", RRF_RT_REG_DWORD, NULL, &v, &n) != ERROR_SUCCESS)
        return FALSE;
    return v == 0;
}

// Picks the palette from the profile's Theme ("system" | "light" | "dark").
static void ThemeResolve(void)
{
    const wchar_t* t = g_profile.theme;
    if (!_wcsicmp(t, L"dark"))       g_dark = TRUE;
    else if (!_wcsicmp(t, L"light")) g_dark = FALSE;
    else                             g_dark = SystemPrefersDark();
    g_pal = g_dark ? g_palDark : g_palLight;
}

static void DeleteThemeBrushes(void)
{
    HBRUSH* all[] = { &g_brBg, &g_brPanel, &g_brTab, &g_brTabSel, &g_brTabHot, &g_brAccent, &g_brMenu, &g_brMenuHot, &g_brField };
    for (int i = 0; i < (int)ARRAYSIZE(all); i++) if (*all[i]) { DeleteObject(*all[i]); *all[i] = NULL; }
}

// (Re)creates the brushes from the current palette. Name kept from the dark-only days.
static void CreateDarkBrushes(void)
{
    if (!g_palReady) { ThemeResolve(); g_palReady = TRUE; }
    DeleteThemeBrushes();
    g_brBg     = CreateSolidBrush(C_BG);
    g_brPanel  = CreateSolidBrush(C_PANEL);
    g_brTab    = CreateSolidBrush(C_TAB);
    g_brTabSel = CreateSolidBrush(C_TABSEL);
    g_brTabHot = CreateSolidBrush(C_TABHOT);
    g_brAccent = CreateSolidBrush(C_ACCENT);
    g_brMenu   = CreateSolidBrush(C_MENU);
    g_brMenuHot= CreateSolidBrush(C_MENUHOT);
    g_brField  = CreateSolidBrush(C_FIELD);
}

// Rounded rectangle with an optional fill and a hairline border, the basic "card" shape.
static void PaintRound(HDC dc, const RECT* r, int radius, COLORREF fill, COLORREF border)
{
    HBRUSH b = CreateSolidBrush(fill);
    HPEN p = CreatePen(PS_SOLID, 1, border);
    HBRUSH ob = (HBRUSH)SelectObject(dc, b);
    HPEN op = (HPEN)SelectObject(dc, p);
    RoundRect(dc, r->left, r->top, r->right, r->bottom, radius, radius);
    SelectObject(dc, ob); SelectObject(dc, op);
    DeleteObject(b); DeleteObject(p);
}

// Group boxes (BS_GROUPBOX) draw their own caption in the system colours. Owner-paint the
// frame + caption from the palette so they match the rest of the dialog in both themes.
static LRESULT CALLBACK GroupSubProc(HWND h, UINT m, WPARAM w, LPARAM l, UINT_PTR id, DWORD_PTR ref)
{
    (void)id; (void)ref;
    if (m == WM_PAINT)
    {
        PAINTSTRUCT ps; HDC dc = BeginPaint(h, &ps);
        RECT rc; GetClientRect(h, &rc);
        wchar_t txt[64] = {0}; GetWindowTextW(h, txt, 64);
        FillRect(dc, &rc, g_brBg);
        HFONT f = (HFONT)SendMessageW(h, WM_GETFONT, 0, 0);
        HFONT of = f ? (HFONT)SelectObject(dc, f) : NULL;
        SIZE ts; GetTextExtentPoint32W(dc, txt, lstrlenW(txt), &ts);
        HPEN pen = CreatePen(PS_SOLID, 1, C_LINE), op = (HPEN)SelectObject(dc, pen);
        HBRUSH ob = (HBRUSH)SelectObject(dc, GetStockObject(NULL_BRUSH));
        RoundRect(dc, rc.left, rc.top + ts.cy / 2, rc.right - 1, rc.bottom - 1, 8, 8);
        SelectObject(dc, ob); SelectObject(dc, op); DeleteObject(pen);
        RECT tr = { rc.left + 8, rc.top, rc.left + 14 + ts.cx, rc.top + ts.cy };
        FillRect(dc, &tr, g_brBg);                       // break the frame line behind the caption
        SetBkMode(dc, TRANSPARENT); SetTextColor(dc, C_DIM);
        TextOutW(dc, rc.left + 11, rc.top, txt, lstrlenW(txt));
        if (of) SelectObject(dc, of);
        EndPaint(h, &ps);
        return 0;
    }
    return DefSubclassProc(h, m, w, l);
}

// Visual style for one control class in the current theme. Immersive dark mode only themes
// the top-level window; edits/combos/buttons/lists are themed individually.
static void ThemeControl(HWND h)
{
    wchar_t cls[48]; GetClassNameW(h, cls, 48);
    if (!_wcsicmp(cls, L"Edit") || !_wcsicmp(cls, L"ComboBox"))
        SetWindowTheme(h, g_dark ? L"DarkMode_CFD" : L"CFD", NULL);
    else if (!_wcsicmp(cls, L"Button"))
    {
        if ((GetWindowLongW(h, GWL_STYLE) & BS_TYPEMASK) == BS_GROUPBOX)
            SetWindowSubclass(h, GroupSubProc, 7, 0);      // owner-paint the caption/frame
        else
            SetWindowTheme(h, g_dark ? L"DarkMode_Explorer" : L"Explorer", NULL);
    }
    else if (!_wcsicmp(cls, L"ListBox") || !_wcsicmp(cls, L"SysListView32") || !_wcsicmp(cls, WC_TABCONTROLW))
        SetWindowTheme(h, g_dark ? L"DarkMode_Explorer" : L"Explorer", NULL);
}

static BOOL CALLBACK ThemeChildProc(HWND h, LPARAM lp) { (void)lp; ThemeControl(h); return TRUE; }

// Title bar, corners and popup menus for one top-level window.
static void ThemeFrame(HWND hwnd)
{
    // Popup menus, scrollbars and combo dropdowns follow the "preferred app mode"
    // (undocumented uxtheme ordinals - stable on Win10 1903+ / Win11).
    HMODULE ux = LoadLibraryExW(L"uxtheme.dll", NULL, LOAD_LIBRARY_SEARCH_SYSTEM32);
    if (ux)
    {
        fnSetPreferredAppMode setMode = (fnSetPreferredAppMode)(void*)GetProcAddress(ux, MAKEINTRESOURCEA(135));
        fnAllowDarkModeForWindow allow = (fnAllowDarkModeForWindow)(void*)GetProcAddress(ux, MAKEINTRESOURCEA(133));
        fnFlushMenuThemes flush = (fnFlushMenuThemes)(void*)GetProcAddress(ux, MAKEINTRESOURCEA(136));
        if (setMode) setMode(g_dark ? APPMODE_FORCEDARK : APPMODE_FORCELIGHT);
        if (allow)   allow(hwnd, g_dark);
        if (flush)   flush();
        FreeLibrary(ux);   // ordinals were called; release our loader ref (called per dialog)
    }
    BOOL dark = g_dark;
    DwmSetWindowAttribute(hwnd, 20 /* DWMWA_USE_IMMERSIVE_DARK_MODE */, &dark, sizeof(dark));
    // Windows 11: rounded corners, a title bar in the window colour so title bar and
    // content read as one surface, and a hairline border. Ignored on Windows 10.
    int corner = PB_DWMWCP_ROUND;
    DwmSetWindowAttribute(hwnd, DWMWA_WINDOW_CORNER_PREFERENCE, &corner, sizeof(corner));
    COLORREF cap = C_BG, txt = C_TEXT, brd = C_LINE;
    DwmSetWindowAttribute(hwnd, DWMWA_CAPTION_COLOR, &cap, sizeof(cap));
    DwmSetWindowAttribute(hwnd, DWMWA_TEXT_COLOR, &txt, sizeof(txt));
    DwmSetWindowAttribute(hwnd, DWMWA_BORDER_COLOR, &brd, sizeof(brd));
}

// Themes a window (title bar, corners) and every child control. Called for the main window
// and once per dialog in WM_INITDIALOG.
static void ApplyWindowTheme(HWND hwnd)
{
    ThemeFrame(hwnd);
    EnumChildWindows(hwnd, ThemeChildProc, 0);
}

// Paint over the 1px line the OS draws under the menu bar.
static void PaintMenuBottomLine(HWND hwnd)
{
    MENUBARINFO mbi; mbi.cbSize = sizeof(mbi);
    if (!GetMenuBarInfo(hwnd, OBJID_MENU, 0, &mbi)) return;
    RECT wr; GetWindowRect(hwnd, &wr);
    RECT r = mbi.rcBar; OffsetRect(&r, -wr.left, -wr.top);
    r.top = r.bottom; r.bottom += 1;
    HDC dc = GetWindowDC(hwnd);
    FillRect(dc, &r, g_brMenu);
    ReleaseDC(hwnd, dc);
}

// Shared colouring for dialog controls (dialog procs return the brush directly).
static INT_PTR DlgCtlColor(WPARAM wp)
{
    HDC dc = (HDC)wp;
    SetTextColor(dc, C_TEXT);
    SetBkColor(dc, C_BG);
    return (INT_PTR)g_brBg;
}

// Text inputs and list boxes in dialogs sit on the field colour.
static INT_PTR DlgFieldColor(WPARAM wp)
{
    HDC dc = (HDC)wp;
    SetTextColor(dc, C_TEXT);
    SetBkColor(dc, C_FIELD);
    return (INT_PTR)g_brField;
}

// Drop-in handling for every WM_CTLCOLOR* a dialog gets. Use inside a dialog proc's switch
// for the common case; dialogs that need per-control colours handle them explicitly.
#define PB_DARK_CTLCOLORS                                                    \
    case WM_CTLCOLOREDIT: case WM_CTLCOLORLISTBOX: return DlgFieldColor(wp); \
    case WM_CTLCOLORDLG: case WM_CTLCOLORBTN: case WM_CTLCOLORSTATIC: return DlgCtlColor(wp)

// Subclass the tab control: background fill + hovered-tab tracking (owner-draw needs it).
static LRESULT CALLBACK TabSubProc(HWND h, UINT m, WPARAM w, LPARAM l, UINT_PTR id, DWORD_PTR ref)
{
    (void)id; (void)ref;
    switch (m)
    {
    case WM_ERASEBKGND:
    {
        RECT rc; GetClientRect(h, &rc);
        FillRect((HDC)w, &rc, g_brBg);
        return 1;
    }
    case WM_PAINT:
    {
        // Fluent "pivot": no tab boxes, just labels; the selected one is bold with a short
        // accent bar under it. Painted here in full instead of by the tab control.
        PAINTSTRUCT ps; HDC dc = BeginPaint(h, &ps);
        RECT rc; GetClientRect(h, &rc);
        FillRect(dc, &rc, g_brBg);
        RECT line = rc; line.top = rc.bottom - 1;
        HBRUSH lb = CreateSolidBrush(C_LINE); FillRect(dc, &line, lb); DeleteObject(lb);
        int sel = TabCtrl_GetCurSel(h), n = TabCtrl_GetItemCount(h);
        SetBkMode(dc, TRANSPARENT);
        for (int i = 0; i < n; i++)
        {
            RECT ir; if (!TabCtrl_GetItemRect(h, i, &ir)) continue;
            ir.top = rc.top; ir.bottom = rc.bottom - 1;
            wchar_t txt[64] = {0};
            TCITEMW ti; ti.mask = TCIF_TEXT; ti.pszText = txt; ti.cchTextMax = 64;
            TabCtrl_GetItem(h, i, &ti);
            BOOL isSel = (i == sel), hot = (i == g_tabHot);
            if (hot && !isSel)
            {
                RECT hr = ir; InflateRect(&hr, -2, -4);
                PaintRound(dc, &hr, 8, C_TABHOT, C_TABHOT);
            }
            HFONT of = (HFONT)SelectObject(dc, isSel && g_hUiBold ? g_hUiBold : g_hUi);
            SetTextColor(dc, isSel ? C_TEXT : (hot ? C_TEXT : C_DIM));
            DrawTextW(dc, txt, -1, &ir, DT_CENTER | DT_VCENTER | DT_SINGLELINE);
            SelectObject(dc, of);
            if (isSel)
            {
                int w = (ir.right - ir.left) / 3; if (w < 16) w = 16;
                int cx = (ir.left + ir.right) / 2;
                RECT bar = { cx - w / 2, ir.bottom - 3, cx + w / 2, ir.bottom };
                PaintRound(dc, &bar, 3, C_ACCENT, C_ACCENT);
            }
        }
        EndPaint(h, &ps);
        return 0;
    }
    case WM_MOUSEMOVE:
    {
        TCHITTESTINFO ht; ht.pt.x = GET_X_LPARAM(l); ht.pt.y = GET_Y_LPARAM(l); ht.flags = 0;
        int hit = TabCtrl_HitTest(h, &ht);
        if (hit != g_tabHot)
        {
            g_tabHot = hit;
            InvalidateRect(h, NULL, FALSE);
            TRACKMOUSEEVENT tme = { sizeof(tme), TME_LEAVE, h, 0 };
            TrackMouseEvent(&tme);
        }
        break;
    }
    case WM_MOUSELEAVE:
        if (g_tabHot != -1) { g_tabHot = -1; InvalidateRect(h, NULL, FALSE); }
        break;
    }
    return DefSubclassProc(h, m, w, l);
}

#endif // PB_UI_THEME_H
