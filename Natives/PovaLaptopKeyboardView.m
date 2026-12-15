#import "PovaLaptopKeyboardView.h"
#import "ios_uikit_bridge.h"
#import "utils.h"
#include "glfw_keycodes.h"

extern bool isUseStackQueueCall;

typedef struct {
    const char *label;
    const char *shiftLabel;
    int keycode;
    unichar normalChar;
    unichar shiftChar;
    CGFloat weight;
    BOOL isModifierToggle;
} PovaKeySpec;

@interface PovaKeyButton : UIButton
@property(nonatomic, assign) PovaKeySpec spec;
@end

@implementation PovaKeyButton
@end

@interface PovaLaptopKeyboardView ()
@property(nonatomic) UILabel *previewLabel;
@property(nonatomic) NSMutableString *previewBuffer;
@property(nonatomic) NSMutableArray<PovaKeyButton *> *allKeyButtons;
@property(nonatomic) BOOL shiftActive;
@property(nonatomic) BOOL capsActive;
@property(nonatomic) BOOL ctrlActive;
@property(nonatomic) BOOL altActive;
@end

@implementation PovaLaptopKeyboardView

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (self) {
        self.previewBuffer = [NSMutableString string];
        self.allKeyButtons = [NSMutableArray array];
        self.backgroundColor = [[UIColor colorWithRed:0.08 green:0.08 blue:0.10 alpha:1.0] colorWithAlphaComponent:0.90];
        self.layer.cornerRadius = 10;
        self.layer.borderWidth = 1.0;
        self.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.16].CGColor;
        self.clipsToBounds = YES;
        [self buildKeyboardUI];
    }
    return self;
}

- (void)clearPreviewBuffer {
    [self.previewBuffer setString:@""];
    [self refreshPreviewLabel];
}

- (void)refreshPreviewLabel {
    if (self.previewBuffer.length == 0) {
        self.previewLabel.text = @"Đang gõ: (chạm phím để nhập hoặc chat...)";
        self.previewLabel.textColor = [UIColor colorWithWhite:0.62 alpha:1.0];
    } else {
        self.previewLabel.text = [NSString stringWithFormat:@"Đang gõ: %@|", self.previewBuffer];
        self.previewLabel.textColor = [UIColor colorWithRed:0.95 green:0.96 blue:0.98 alpha:1.0];
    }
}

- (int)currentGlfwMods {
    int mods = 0;
    if (self.shiftActive || self.capsActive) mods |= GLFW_MOD_SHIFT;
    if (self.ctrlActive) mods |= GLFW_MOD_CONTROL;
    if (self.altActive) mods |= GLFW_MOD_ALT;
    if (self.capsActive) mods |= GLFW_MOD_CAPS_LOCK;
    return mods;
}

- (void)refreshKeycapLabelsAndColors {
    BOOL upper = self.shiftActive || self.capsActive;
    UIColor *normalBg = [UIColor colorWithRed:0.17 green:0.18 blue:0.21 alpha:0.95];
    UIColor *specialBg = [UIColor colorWithRed:0.13 green:0.14 blue:0.17 alpha:0.95];
    UIColor *activeBg = [UIColor colorWithRed:0.15 green:0.39 blue:0.92 alpha:1.0];

    for (PovaKeyButton *btn in self.allKeyButtons) {
        PovaKeySpec s = btn.spec;
        if (s.normalChar != 0 && s.shiftLabel != NULL) {
            BOOL useShift = self.shiftActive;
            if (s.normalChar >= 'a' && s.normalChar <= 'z') {
                useShift = upper;
            }
            NSString *title = [NSString stringWithUTF8String:(useShift ? s.shiftLabel : s.label)];
            [btn setTitle:title forState:UIControlStateNormal];
        }
        BOOL isActiveMod = NO;
        if (s.keycode == GLFW_KEY_LEFT_SHIFT) isActiveMod = self.shiftActive;
        else if (s.keycode == GLFW_KEY_CAPS_LOCK) isActiveMod = self.capsActive;
        else if (s.keycode == GLFW_KEY_LEFT_CONTROL) isActiveMod = self.ctrlActive;
        else if (s.keycode == GLFW_KEY_LEFT_ALT) isActiveMod = self.altActive;

        if (isActiveMod) {
            btn.backgroundColor = activeBg;
        } else if (s.normalChar == 0) {
            btn.backgroundColor = specialBg;
        } else {
            btn.backgroundColor = normalBg;
        }
    }
}

- (void)sendCharToGame:(unichar)ch mods:(int)mods {
    if (isUseStackQueueCall) {
        CallbackBridge_nativeSendCharMods(ch, mods);
    } else {
        CallbackBridge_nativeSendChar(ch);
    }
}

- (void)keyTouchDown:(PovaKeyButton *)btn {
    PovaKeySpec s = btn.spec;
    btn.alpha = 0.65;

    if (s.isModifierToggle) {
        if (s.keycode == GLFW_KEY_LEFT_SHIFT) {
            self.shiftActive = !self.shiftActive;
            CallbackBridge_nativeSendKey(GLFW_KEY_LEFT_SHIFT, 0, self.shiftActive ? 1 : 0, [self currentGlfwMods]);
        } else if (s.keycode == GLFW_KEY_CAPS_LOCK) {
            self.capsActive = !self.capsActive;
            CallbackBridge_nativeSendKey(GLFW_KEY_CAPS_LOCK, 0, 1, [self currentGlfwMods]);
            CallbackBridge_nativeSendKey(GLFW_KEY_CAPS_LOCK, 0, 0, [self currentGlfwMods]);
        } else if (s.keycode == GLFW_KEY_LEFT_CONTROL) {
            self.ctrlActive = !self.ctrlActive;
            CallbackBridge_nativeSendKey(GLFW_KEY_LEFT_CONTROL, 0, self.ctrlActive ? 1 : 0, [self currentGlfwMods]);
        } else if (s.keycode == GLFW_KEY_LEFT_ALT) {
            self.altActive = !self.altActive;
            CallbackBridge_nativeSendKey(GLFW_KEY_LEFT_ALT, 0, self.altActive ? 1 : 0, [self currentGlfwMods]);
        }
        [self refreshKeycapLabelsAndColors];
        return;
    }

    int mods = [self currentGlfwMods];
    CallbackBridge_nativeSendKey(s.keycode, 0, 1, mods);

    if (s.normalChar != 0 && !self.ctrlActive && !self.altActive) {
        BOOL useShift = self.shiftActive;
        if (s.normalChar >= 'a' && s.normalChar <= 'z') {
            useShift = (self.shiftActive || self.capsActive);
        }
        unichar ch = useShift ? s.shiftChar : s.normalChar;
        [self sendCharToGame:ch mods:mods];
        [self.previewBuffer appendFormat:@"%C", ch];
        [self refreshPreviewLabel];

        if (self.shiftActive) {
            self.shiftActive = NO;
            CallbackBridge_nativeSendKey(GLFW_KEY_LEFT_SHIFT, 0, 0, [self currentGlfwMods]);
            [self refreshKeycapLabelsAndColors];
        }
    } else if (s.keycode == GLFW_KEY_BACKSPACE) {
        if (self.previewBuffer.length > 0) {
            [self.previewBuffer deleteCharactersInRange:NSMakeRange(self.previewBuffer.length - 1, 1)];
            [self refreshPreviewLabel];
        }
    } else if (s.keycode == GLFW_KEY_ENTER || s.keycode == GLFW_KEY_ESCAPE) {
        [self clearPreviewBuffer];
    }
}

- (void)keyTouchUp:(PovaKeyButton *)btn {
    PovaKeySpec s = btn.spec;
    btn.alpha = 1.0;
    if (s.isModifierToggle) {
        return;
    }
    CallbackBridge_nativeSendKey(s.keycode, 0, 0, [self currentGlfwMods]);
}

- (void)actionSendEnter {
    int mods = [self currentGlfwMods];
    CallbackBridge_nativeSendKey(GLFW_KEY_ENTER, 0, 1, mods);
    CallbackBridge_nativeSendKey(GLFW_KEY_ENTER, 0, 0, mods);
    [self clearPreviewBuffer];
}

- (void)actionCloseKeyboard {
    if (self.shiftActive) {
        self.shiftActive = NO;
        CallbackBridge_nativeSendKey(GLFW_KEY_LEFT_SHIFT, 0, 0, 0);
    }
    if (self.ctrlActive) {
        self.ctrlActive = NO;
        CallbackBridge_nativeSendKey(GLFW_KEY_LEFT_CONTROL, 0, 0, 0);
    }
    if (self.altActive) {
        self.altActive = NO;
        CallbackBridge_nativeSendKey(GLFW_KEY_LEFT_ALT, 0, 0, 0);
    }
    [self refreshKeycapLabelsAndColors];
    if (self.onRequestClose) {
        self.onRequestClose();
    }
}

- (UIView *)buildRowWithSpecs:(const PovaKeySpec *)specs count:(NSUInteger)count {
    UIView *rowView = [UIView new];
    rowView.translatesAutoresizingMaskIntoConstraints = NO;

    CGFloat totalWeight = 0.0;
    for (NSUInteger i = 0; i < count; i++) {
        totalWeight += specs[i].weight;
    }

    UIView *prev = nil;
    CGFloat gap = 3.0;
    for (NSUInteger i = 0; i < count; i++) {
        PovaKeySpec s = specs[i];
        PovaKeyButton *btn = [PovaKeyButton buttonWithType:UIButtonTypeCustom];
        btn.translatesAutoresizingMaskIntoConstraints = NO;
        btn.spec = s;
        [btn setTitle:[NSString stringWithUTF8String:s.label] forState:UIControlStateNormal];
        [btn setTitleColor:[UIColor colorWithRed:0.94 green:0.95 blue:0.97 alpha:1.0] forState:UIControlStateNormal];
        btn.titleLabel.font = [UIFont systemFontOfSize:(s.normalChar == 0 ? 10.5 : 12.0) weight:UIFontWeightSemibold];
        btn.titleLabel.adjustsFontSizeToFitWidth = YES;
        btn.titleLabel.minimumScaleFactor = 0.65;
        btn.layer.cornerRadius = 5;
        btn.layer.borderWidth = 0.5;
        btn.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.12].CGColor;
        [btn addTarget:self action:@selector(keyTouchDown:) forControlEvents:UIControlEventTouchDown];
        [btn addTarget:self action:@selector(keyTouchUp:) forControlEvents:UIControlEventTouchUpInside | UIControlEventTouchUpOutside | UIControlEventTouchCancel];

        [rowView addSubview:btn];
        [self.allKeyButtons addObject:btn];

        [NSLayoutConstraint activateConstraints:@[
            [btn.topAnchor constraintEqualToAnchor:rowView.topAnchor],
            [btn.bottomAnchor constraintEqualToAnchor:rowView.bottomAnchor],
            prev ? [btn.leadingAnchor constraintEqualToAnchor:prev.trailingAnchor constant:gap]
                 : [btn.leadingAnchor constraintEqualToAnchor:rowView.leadingAnchor],
        ]];
        if (i == count - 1) {
            [btn.trailingAnchor constraintEqualToAnchor:rowView.trailingAnchor].active = YES;
        }
        if (prev) {
            CGFloat ratio = s.weight / specs[0].weight;
            PovaKeyButton *firstBtn = (PovaKeyButton *)rowView.subviews.firstObject;
            [btn.widthAnchor constraintEqualToAnchor:firstBtn.widthAnchor multiplier:ratio].active = YES;
        }
        prev = btn;
    }
    return rowView;
}

- (UIButton *)makeBarButton:(NSString *)title bg:(UIColor *)bg action:(SEL)action {
    UIButton *b = [UIButton buttonWithType:UIButtonTypeSystem];
    b.translatesAutoresizingMaskIntoConstraints = NO;
    [b setTitle:title forState:UIControlStateNormal];
    [b setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    b.titleLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightBold];
    b.backgroundColor = bg;
    b.layer.cornerRadius = 5;
    b.contentEdgeInsets = UIEdgeInsetsMake(2, 9, 2, 9);
    [b addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return b;
}

- (void)buildKeyboardUI {
    // Top Live Input Preview Bar
    UIView *previewBar = [UIView new];
    previewBar.translatesAutoresizingMaskIntoConstraints = NO;
    previewBar.backgroundColor = [UIColor colorWithRed:0.05 green:0.06 blue:0.08 alpha:0.95];
    previewBar.layer.cornerRadius = 6;
    previewBar.layer.borderWidth = 0.5;
    previewBar.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.14].CGColor;

    self.previewLabel = [UILabel new];
    self.previewLabel.translatesAutoresizingMaskIntoConstraints = NO;
    self.previewLabel.font = [UIFont monospacedSystemFontOfSize:12 weight:UIFontWeightMedium];
    self.previewLabel.lineBreakMode = NSLineBreakByTruncatingHead;
    [self refreshPreviewLabel];

    UIButton *btnSend = [self makeBarButton:@"Gửi" bg:[UIColor colorWithRed:0.15 green:0.39 blue:0.92 alpha:1.0] action:@selector(actionSendEnter)];
    UIButton *btnClear = [self makeBarButton:@"Xóa" bg:[UIColor colorWithRed:0.24 green:0.25 blue:0.29 alpha:1.0] action:@selector(clearPreviewBuffer)];
    UIButton *btnClose = [self makeBarButton:@"✕ Ẩn" bg:[UIColor colorWithRed:0.65 green:0.18 blue:0.20 alpha:1.0] action:@selector(actionCloseKeyboard)];

    [previewBar addSubview:self.previewLabel];
    [previewBar addSubview:btnSend];
    [previewBar addSubview:btnClear];
    [previewBar addSubview:btnClose];

    [NSLayoutConstraint activateConstraints:@[
        [self.previewLabel.leadingAnchor constraintEqualToAnchor:previewBar.leadingAnchor constant:8],
        [self.previewLabel.centerYAnchor constraintEqualToAnchor:previewBar.centerYAnchor],
        [self.previewLabel.trailingAnchor constraintLessThanOrEqualToAnchor:btnSend.leadingAnchor constant:-6],

        [btnClose.trailingAnchor constraintEqualToAnchor:previewBar.trailingAnchor constant:-4],
        [btnClose.centerYAnchor constraintEqualToAnchor:previewBar.centerYAnchor],
        [btnClose.heightAnchor constraintEqualToConstant:22],

        [btnClear.trailingAnchor constraintEqualToAnchor:btnClose.leadingAnchor constant:-4],
        [btnClear.centerYAnchor constraintEqualToAnchor:previewBar.centerYAnchor],
        [btnClear.heightAnchor constraintEqualToConstant:22],

        [btnSend.trailingAnchor constraintEqualToAnchor:btnClear.leadingAnchor constant:-4],
        [btnSend.centerYAnchor constraintEqualToAnchor:previewBar.centerYAnchor],
        [btnSend.heightAnchor constraintEqualToConstant:22],
    ]];

    static const PovaKeySpec row1[] = {
        {"ESC", NULL, GLFW_KEY_ESCAPE, 0, 0, 1.15, NO},
        {"F1",  NULL, GLFW_KEY_F1,  0, 0, 1.0, NO},
        {"F2",  NULL, GLFW_KEY_F2,  0, 0, 1.0, NO},
        {"F3",  NULL, GLFW_KEY_F3,  0, 0, 1.0, NO},
        {"F4",  NULL, GLFW_KEY_F4,  0, 0, 1.0, NO},
        {"F5",  NULL, GLFW_KEY_F5,  0, 0, 1.0, NO},
        {"F6",  NULL, GLFW_KEY_F6,  0, 0, 1.0, NO},
        {"F7",  NULL, GLFW_KEY_F7,  0, 0, 1.0, NO},
        {"F8",  NULL, GLFW_KEY_F8,  0, 0, 1.0, NO},
        {"F9",  NULL, GLFW_KEY_F9,  0, 0, 1.0, NO},
        {"F10", NULL, GLFW_KEY_F10, 0, 0, 1.0, NO},
        {"F11", NULL, GLFW_KEY_F11, 0, 0, 1.0, NO},
        {"F12", NULL, GLFW_KEY_F12, 0, 0, 1.0, NO},
        {"DEL", NULL, GLFW_KEY_DELETE, 0, 0, 1.15, NO},
    };
    static const PovaKeySpec row2[] = {
        {"`", "~", GLFW_KEY_GRAVE_ACCENT, '`', '~', 1.0, NO},
        {"1", "!", GLFW_KEY_1, '1', '!', 1.0, NO},
        {"2", "@", GLFW_KEY_2, '2', '@', 1.0, NO},
        {"3", "#", GLFW_KEY_3, '3', '#', 1.0, NO},
        {"4", "$", GLFW_KEY_4, '4', '$', 1.0, NO},
        {"5", "%", GLFW_KEY_5, '5', '%', 1.0, NO},
        {"6", "^", GLFW_KEY_6, '6', '^', 1.0, NO},
        {"7", "&", GLFW_KEY_7, '7', '&', 1.0, NO},
        {"8", "*", GLFW_KEY_8, '8', '*', 1.0, NO},
        {"9", "(", GLFW_KEY_9, '9', '(', 1.0, NO},
        {"0", ")", GLFW_KEY_0, '0', ')', 1.0, NO},
        {"-", "_", GLFW_KEY_MINUS, '-', '_', 1.0, NO},
        {"=", "+", GLFW_KEY_EQUAL, '=', '+', 1.0, NO},
        {"⌫", NULL, GLFW_KEY_BACKSPACE, 0, 0, 1.5, NO},
    };
    static const PovaKeySpec row3[] = {
        {"TAB", NULL, GLFW_KEY_TAB, 0, 0, 1.35, NO},
        {"q", "Q", GLFW_KEY_Q, 'q', 'Q', 1.0, NO},
        {"w", "W", GLFW_KEY_W, 'w', 'W', 1.0, NO},
        {"e", "E", GLFW_KEY_E, 'e', 'E', 1.0, NO},
        {"r", "R", GLFW_KEY_R, 'r', 'R', 1.0, NO},
        {"t", "T", GLFW_KEY_T, 't', 'T', 1.0, NO},
        {"y", "Y", GLFW_KEY_Y, 'y', 'Y', 1.0, NO},
        {"u", "U", GLFW_KEY_U, 'u', 'U', 1.0, NO},
        {"i", "I", GLFW_KEY_I, 'i', 'I', 1.0, NO},
        {"o", "O", GLFW_KEY_O, 'o', 'O', 1.0, NO},
        {"p", "P", GLFW_KEY_P, 'p', 'P', 1.0, NO},
        {"[", "{", GLFW_KEY_LEFT_BRACKET,  '[', '{', 1.0, NO},
        {"]", "}", GLFW_KEY_RIGHT_BRACKET, ']', '}', 1.0, NO},
        {"\\", "|", GLFW_KEY_BACKSLASH, '\\', '|', 1.15, NO},
    };
    static const PovaKeySpec row4[] = {
        {"CAPS", NULL, GLFW_KEY_CAPS_LOCK, 0, 0, 1.55, YES},
        {"a", "A", GLFW_KEY_A, 'a', 'A', 1.0, NO},
        {"s", "S", GLFW_KEY_S, 's', 'S', 1.0, NO},
        {"d", "D", GLFW_KEY_D, 'd', 'D', 1.0, NO},
        {"f", "F", GLFW_KEY_F, 'f', 'F', 1.0, NO},
        {"g", "G", GLFW_KEY_G, 'g', 'G', 1.0, NO},
        {"h", "H", GLFW_KEY_H, 'h', 'H', 1.0, NO},
        {"j", "J", GLFW_KEY_J, 'j', 'J', 1.0, NO},
        {"k", "K", GLFW_KEY_K, 'k', 'K', 1.0, NO},
        {"l", "L", GLFW_KEY_L, 'l', 'L', 1.0, NO},
        {";", ":", GLFW_KEY_SEMICOLON,  ';', ':', 1.0, NO},
        {"'", "\"", GLFW_KEY_APOSTROPHE, '\'', '"', 1.0, NO},
        {"ENTER", NULL, GLFW_KEY_ENTER, 0, 0, 1.95, NO},
    };
    static const PovaKeySpec row5[] = {
        {"SHIFT", NULL, GLFW_KEY_LEFT_SHIFT, 0, 0, 1.9, YES},
        {"z", "Z", GLFW_KEY_Z, 'z', 'Z', 1.0, NO},
        {"x", "X", GLFW_KEY_X, 'x', 'X', 1.0, NO},
        {"c", "C", GLFW_KEY_C, 'c', 'C', 1.0, NO},
        {"v", "V", GLFW_KEY_V, 'v', 'V', 1.0, NO},
        {"b", "B", GLFW_KEY_B, 'b', 'B', 1.0, NO},
        {"n", "N", GLFW_KEY_N, 'n', 'N', 1.0, NO},
        {"m", "M", GLFW_KEY_M, 'm', 'M', 1.0, NO},
        {",", "<", GLFW_KEY_COMMA,  ',', '<', 1.0, NO},
        {".", ">", GLFW_KEY_PERIOD, '.', '>', 1.0, NO},
        {"/", "?", GLFW_KEY_SLASH,  '/', '?', 1.0, NO},
        {"RSHIFT", NULL, GLFW_KEY_RIGHT_SHIFT, 0, 0, 1.6, NO},
    };
    static const PovaKeySpec row6[] = {
        {"CTRL", NULL, GLFW_KEY_LEFT_CONTROL, 0, 0, 1.5, YES},
        {"ALT",  NULL, GLFW_KEY_LEFT_ALT,     0, 0, 1.4, YES},
        {"SPACE", "SPACE", GLFW_KEY_SPACE, ' ', ' ', 6.6, NO},
        {"◀", NULL, GLFW_KEY_DPAD_LEFT,  0, 0, 1.25, NO},
        {"▲", NULL, GLFW_KEY_DPAD_UP,    0, 0, 1.25, NO},
        {"▼", NULL, GLFW_KEY_DPAD_DOWN,  0, 0, 1.25, NO},
        {"▶", NULL, GLFW_KEY_DPAD_RIGHT, 0, 0, 1.25, NO},
    };

    UIView *r1 = [self buildRowWithSpecs:row1 count:(sizeof(row1) / sizeof(row1[0]))];
    UIView *r2 = [self buildRowWithSpecs:row2 count:(sizeof(row2) / sizeof(row2[0]))];
    UIView *r3 = [self buildRowWithSpecs:row3 count:(sizeof(row3) / sizeof(row3[0]))];
    UIView *r4 = [self buildRowWithSpecs:row4 count:(sizeof(row4) / sizeof(row4[0]))];
    UIView *r5 = [self buildRowWithSpecs:row5 count:(sizeof(row5) / sizeof(row5[0]))];
    UIView *r6 = [self buildRowWithSpecs:row6 count:(sizeof(row6) / sizeof(row6[0]))];

    UIStackView *keysStack = [[UIStackView alloc] initWithArrangedSubviews:@[r1, r2, r3, r4, r5, r6]];
    keysStack.translatesAutoresizingMaskIntoConstraints = NO;
    keysStack.axis = UILayoutConstraintAxisVertical;
    keysStack.distribution = UIStackViewDistributionFillEqually;
    keysStack.spacing = 3.0;

    [self addSubview:previewBar];
    [self addSubview:keysStack];

    [NSLayoutConstraint activateConstraints:@[
        [previewBar.topAnchor constraintEqualToAnchor:self.topAnchor constant:5],
        [previewBar.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:6],
        [previewBar.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-6],
        [previewBar.heightAnchor constraintEqualToConstant:28],

        [keysStack.topAnchor constraintEqualToAnchor:previewBar.bottomAnchor constant:4],
        [keysStack.leadingAnchor constraintEqualToAnchor:self.leadingAnchor constant:6],
        [keysStack.trailingAnchor constraintEqualToAnchor:self.trailingAnchor constant:-6],
        [keysStack.bottomAnchor constraintEqualToAnchor:self.bottomAnchor constant:-6],
    ]];

    [self refreshKeycapLabelsAndColors];
}

@end
