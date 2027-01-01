#import "VCAHomeController.h"
#import "VCASettings.h"
#import "VCAVoiceController.h"
#import <math.h>
#import <QuartzCore/QuartzCore.h>
#import <os/log.h>

@interface VCAHomeController ()
@property (nonatomic, strong) CAGradientLayer *backgroundGradient;
@property (nonatomic, strong) UISwitch *enabledSwitch;
@property (nonatomic, strong) UISwitch *liveEnabledSwitch;
@property (nonatomic, strong) UILabel *enabledStatusLabel;
@end

@implementation VCAHomeController

- (instancetype)init {
    self = [super init];
    if (self) {
        os_log(OS_LOG_DEFAULT, "[VoiceTone] init class=%{public}@", NSStringFromClass([self class]));
    }
    return self;
}

- (instancetype)initWithNibName:(NSString *)nibNameOrNil bundle:(NSBundle *)nibBundleOrNil {
    self = [super initWithNibName:nibNameOrNil bundle:nibBundleOrNil];
    if (self) {
        os_log(OS_LOG_DEFAULT, "[VoiceTone] initWithNibName class=%{public}@", NSStringFromClass([self class]));
    }
    return self;
}

- (void)viewDidLoad {
    os_log(OS_LOG_DEFAULT, "[VoiceTone] viewDidLoad class=%{public}@", NSStringFromClass([self class]));
    [super viewDidLoad];
    self.title = @"Voice Tone";
    self.table.backgroundColor = UIColor.clearColor;
    self.table.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.table.tableFooterView = [UIView new];
    [self setupBackground];
    [self setupInterface];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    self.backgroundGradient.frame = self.view.bounds;

    UIView *header = self.table.tableHeaderView;
    CGFloat width = CGRectGetWidth(self.table.bounds);
    if (!header || width <= 0) return;

    CGSize fittingSize = [header systemLayoutSizeFittingSize:CGSizeMake(width, UIViewNoIntrinsicMetric)
                              withHorizontalFittingPriority:UILayoutPriorityRequired
                                    verticalFittingPriority:UILayoutPriorityFittingSizeLevel];
    if (fabs(CGRectGetHeight(header.frame) - fittingSize.height) > 0.5) {
        header.frame = CGRectMake(0, 0, width, fittingSize.height);
        self.table.tableHeaderView = header;
    }
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.enabledSwitch.on = [VCASettings isEnabled];
    self.enabledStatusLabel.text = self.enabledSwitch.isOn ? @"Đang bật" : @"Đang tắt";
    self.liveEnabledSwitch.on = [VCASettings isLiveEnabled];
}

- (void)setupBackground {
    self.backgroundGradient = [CAGradientLayer layer];
    self.backgroundGradient.colors = @[
        (__bridge id)[UIColor colorWithRed:0.30 green:0.12 blue:0.55 alpha:1].CGColor,
        (__bridge id)[UIColor colorWithRed:0.07 green:0.06 blue:0.12 alpha:1].CGColor,
        (__bridge id)[UIColor colorWithRed:0.35 green:0.10 blue:0.30 alpha:1].CGColor
    ];
    self.backgroundGradient.locations = @[@0.0, @0.5, @1.0];
    self.backgroundGradient.startPoint = CGPointMake(0, 0);
    self.backgroundGradient.endPoint = CGPointMake(1, 1);
    [self.view.layer insertSublayer:self.backgroundGradient atIndex:0];
}

- (void)setupInterface {
    UIView *header = [[UIView alloc] initWithFrame:CGRectZero];

    UIStackView *stack = [[UIStackView alloc] init];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 16;
    [header addSubview:stack];

    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:header.topAnchor constant:22],
        [stack.leadingAnchor constraintEqualToAnchor:header.leadingAnchor constant:20],
        [stack.trailingAnchor constraintEqualToAnchor:header.trailingAnchor constant:-20],
        [stack.bottomAnchor constraintEqualToAnchor:header.bottomAnchor constant:-25],
        [stack.widthAnchor constraintEqualToAnchor:header.widthAnchor constant:-40]
    ]];

    [stack addArrangedSubview:[self headerView]];
    [stack addArrangedSubview:[self pill:@"Hold the name for startup options"]];
    [stack addArrangedSubview:[self mediaCard]];
    [stack addArrangedSubview:[self enableRow]];
    [stack addArrangedSubview:[self liveEnableRow]];
    [stack addArrangedSubview:[self sectionTitle:@"TÙY CHỈNH"]];
    [stack addArrangedSubview:[self sectionWithTitle:@"Tùy chỉnh giọng nói" subtitle:@"Pitch, tốc độ, cao độ" symbol:@"slider.horizontal.3" color:UIColor.systemPurpleColor action:nil]];
    UIView *voiceSection = [self sectionTitle:@"GIỌNG NÓI"];
    [stack addArrangedSubview:voiceSection];
    [stack setCustomSpacing:8 afterView:voiceSection];
    [stack addArrangedSubview:[self sectionWithTitle:@"Chọn giọng nữ" subtitle:@"Tự nhiên, Ngọt ngào, Trong trẻo, Dịu dàng" symbol:@"person.wave.2.fill" color:UIColor.systemPurpleColor action:@selector(openVoiceController)]];

    self.table.tableHeaderView = header;
}

- (NSMutableArray *)specifiers {
    return [NSMutableArray array];
}

- (UIView *)headerView {
    UIView *v = [UIView new];
    UIStackView *row = [[UIStackView alloc] init];
    row.translatesAutoresizingMaskIntoConstraints = NO;
    row.axis = UILayoutConstraintAxisHorizontal;
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = 9;

    UILabel *title = [UILabel new];
    title.text = @"Voice Change Anime";
    title.textColor = UIColor.whiteColor;
    title.font = [UIFont systemFontOfSize:24 weight:UIFontWeightBold];
    title.adjustsFontSizeToFitWidth = YES;

    UILabel *badge = [UILabel new];
    badge.text = @"v1.0.0";
    badge.textColor = [UIColor colorWithRed:0.82 green:0.72 blue:1 alpha:1];
    badge.font = [UIFont systemFontOfSize:11 weight:UIFontWeightBold];
    badge.backgroundColor = [UIColor colorWithRed:0.55 green:0.36 blue:0.95 alpha:0.16];
    badge.layer.cornerRadius = 9;
    badge.clipsToBounds = YES;
    badge.textAlignment = NSTextAlignmentCenter;

    [row addArrangedSubview:title];
    [row addArrangedSubview:badge];
    [v addSubview:row];

    [NSLayoutConstraint activateConstraints:@[
        [row.topAnchor constraintEqualToAnchor:v.topAnchor],
        [row.bottomAnchor constraintEqualToAnchor:v.bottomAnchor],
        [row.leadingAnchor constraintEqualToAnchor:v.leadingAnchor],
        [row.trailingAnchor constraintLessThanOrEqualToAnchor:v.trailingAnchor],
        [badge.widthAnchor constraintGreaterThanOrEqualToConstant:56],
        [badge.heightAnchor constraintEqualToConstant:25]
    ]];
    return v;
}

- (UIView *)pill:(NSString *)text {
    UILabel *label = [UILabel new];
    label.text = text;
    label.textColor = [UIColor colorWithWhite:0.82 alpha:1];
    label.font = [UIFont systemFontOfSize:11 weight:UIFontWeightMedium];
    label.textAlignment = NSTextAlignmentCenter;

    UIView *pill = [UIView new];
    pill.backgroundColor = [UIColor colorWithWhite:1 alpha:0.08];
    pill.layer.cornerRadius = 15;
    [pill addSubview:label];
    label.translatesAutoresizingMaskIntoConstraints = NO;

    [NSLayoutConstraint activateConstraints:@[
        [label.topAnchor constraintEqualToAnchor:pill.topAnchor constant:9],
        [label.bottomAnchor constraintEqualToAnchor:pill.bottomAnchor constant:-9],
        [label.leadingAnchor constraintEqualToAnchor:pill.leadingAnchor constant:13],
        [label.trailingAnchor constraintEqualToAnchor:pill.trailingAnchor constant:-13]
    ]];
    return pill;
}

- (UIView *)mediaCard {
    UIView *card = [self darkCard];
    UIStackView *stack = [[UIStackView alloc] init];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 8;
    [card addSubview:stack];

    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:card.topAnchor constant:12],
        [stack.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:12],
        [stack.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-12],
        [stack.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-12]
    ]];

    UIView *top = [UIView new];
    UIView *cover = [UIView new];
    cover.translatesAutoresizingMaskIntoConstraints = NO;
    cover.layer.cornerRadius = 15;
    cover.clipsToBounds = YES;
    CAGradientLayer *gradient = [CAGradientLayer layer];
    gradient.colors = @[
        (__bridge id)[UIColor colorWithRed:0.48 green:0.25 blue:0.95 alpha:1].CGColor,
        (__bridge id)[UIColor colorWithRed:0.95 green:0.30 blue:0.65 alpha:1].CGColor
    ];
    gradient.frame = CGRectMake(0, 0, 64, 64);
    [cover.layer addSublayer:gradient];

    UIImageView *coverIcon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"waveform"]];
    coverIcon.translatesAutoresizingMaskIntoConstraints = NO;
    coverIcon.tintColor = UIColor.whiteColor;
    [cover addSubview:coverIcon];

    UIStackView *bars = [[UIStackView alloc] init];
    bars.translatesAutoresizingMaskIntoConstraints = NO;
    bars.axis = UILayoutConstraintAxisVertical;
    bars.spacing = 7;
    for (NSNumber *width in @[@135, @95]) {
        UIView *bar = [UIView new];
        bar.backgroundColor = [UIColor colorWithWhite:1 alpha:0.13];
        bar.layer.cornerRadius = 2.5;
        [bar.widthAnchor constraintEqualToConstant:width.doubleValue].active = YES;
        [bar.heightAnchor constraintEqualToConstant:5].active = YES;
        [bars addArrangedSubview:bar];
    }
    UIImageView *wave = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"waveform"]];
    wave.tintColor = [UIColor colorWithRed:0.72 green:0.50 blue:1 alpha:1];
    [wave.widthAnchor constraintEqualToConstant:28].active = YES;
    [wave.heightAnchor constraintEqualToConstant:22].active = YES;
    [bars addArrangedSubview:wave];

    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[cover, bars]];
    row.axis = UILayoutConstraintAxisHorizontal;
    row.alignment = UIStackViewAlignmentCenter;
    row.spacing = 16;
    row.translatesAutoresizingMaskIntoConstraints = NO;
    [top addSubview:row];

    [NSLayoutConstraint activateConstraints:@[
        [row.topAnchor constraintEqualToAnchor:top.topAnchor],
        [row.leadingAnchor constraintEqualToAnchor:top.leadingAnchor],
        [row.trailingAnchor constraintLessThanOrEqualToAnchor:top.trailingAnchor],
        [row.bottomAnchor constraintEqualToAnchor:top.bottomAnchor],
        [cover.widthAnchor constraintEqualToConstant:64],
        [cover.heightAnchor constraintEqualToConstant:64],
        [coverIcon.centerXAnchor constraintEqualToAnchor:cover.centerXAnchor],
        [coverIcon.centerYAnchor constraintEqualToAnchor:cover.centerYAnchor],
        [coverIcon.widthAnchor constraintEqualToConstant:26],
        [coverIcon.heightAnchor constraintEqualToConstant:26]
    ]];
    [stack addArrangedSubview:top];

    UIView *track = [UIView new];
    track.backgroundColor = [UIColor colorWithWhite:1 alpha:0.12];
    track.layer.cornerRadius = 2;
    [track.heightAnchor constraintEqualToConstant:4].active = YES;
    UIView *fill = [UIView new];
    fill.translatesAutoresizingMaskIntoConstraints = NO;
    fill.backgroundColor = [UIColor colorWithRed:0.70 green:0.42 blue:1 alpha:1];
    fill.layer.cornerRadius = 2;
    [track addSubview:fill];
    [NSLayoutConstraint activateConstraints:@[
        [fill.leadingAnchor constraintEqualToAnchor:track.leadingAnchor],
        [fill.topAnchor constraintEqualToAnchor:track.topAnchor],
        [fill.bottomAnchor constraintEqualToAnchor:track.bottomAnchor],
        [fill.widthAnchor constraintEqualToAnchor:track.widthAnchor multiplier:0.32]
    ]];
    [stack addArrangedSubview:track];

    UIStackView *times = [[UIStackView alloc] initWithArrangedSubviews:@[
        [self timeLabel:@"1:11"], [self timeLabel:@"-2:32"]
    ]];
    times.axis = UILayoutConstraintAxisHorizontal;
    times.distribution = UIStackViewDistributionEqualSpacing;
    [stack addArrangedSubview:times];

    UIStackView *controls = [UIStackView new];
    controls.axis = UILayoutConstraintAxisHorizontal;
    controls.distribution = UIStackViewDistributionEqualSpacing;
    for (NSString *symbol in @[@"backward.fill", @"pause.fill", @"forward.fill"]) {
        UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
        [button setImage:[UIImage systemImageNamed:symbol] forState:UIControlStateNormal];
        button.tintColor = [UIColor colorWithRed:0.78 green:0.65 blue:1 alpha:1];
        button.backgroundColor = [UIColor colorWithWhite:1 alpha:0.07];
        button.layer.cornerRadius = 18;
        [button.widthAnchor constraintEqualToConstant:36].active = YES;
        [button.heightAnchor constraintEqualToConstant:36].active = YES;
        [controls addArrangedSubview:button];
    }
    [stack addArrangedSubview:controls];
    return card;
}

- (UILabel *)timeLabel:(NSString *)text {
    UILabel *label = [UILabel new];
    label.text = text;
    label.textColor = [UIColor colorWithWhite:0.60 alpha:1];
    label.font = [UIFont monospacedDigitSystemFontOfSize:10 weight:UIFontWeightMedium];
    return label;
}

- (UIView *)enableRow {
    UIView *row = [UIView new];
    UIStackView *labels = [UIStackView new];
    labels.translatesAutoresizingMaskIntoConstraints = NO;
    labels.axis = UILayoutConstraintAxisVertical;
    labels.spacing = 2;

    UILabel *label = [UILabel new];
    label.text = @"Bật";
    label.textColor = UIColor.whiteColor;
    label.font = [UIFont systemFontOfSize:16 weight:UIFontWeightSemibold];

    self.enabledStatusLabel = [UILabel new];
    self.enabledStatusLabel.text = [VCASettings isEnabled] ? @"Đang bật" : @"Đang tắt";
    self.enabledStatusLabel.textColor = [UIColor colorWithWhite:0.68 alpha:1];
    self.enabledStatusLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightRegular];
    [labels addArrangedSubview:label];
    [labels addArrangedSubview:self.enabledStatusLabel];

    self.enabledSwitch = [[UISwitch alloc] init];
    self.enabledSwitch.translatesAutoresizingMaskIntoConstraints = NO;
    self.enabledSwitch.onTintColor = [UIColor colorWithRed:0.58 green:0.34 blue:0.95 alpha:1];
    self.enabledSwitch.on = [VCASettings isEnabled];
    [self.enabledSwitch addTarget:self action:@selector(toggleChanged:) forControlEvents:UIControlEventValueChanged];

    [row addSubview:labels];
    [row addSubview:self.enabledSwitch];
    [NSLayoutConstraint activateConstraints:@[
        [row.heightAnchor constraintEqualToConstant:48],
        [labels.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:4],
        [labels.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [self.enabledSwitch.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-4],
        [self.enabledSwitch.centerYAnchor constraintEqualToAnchor:row.centerYAnchor]
    ]];
    return row;
}

- (void)toggleChanged:(UISwitch *)sender {
    [VCASettings setEnabled:sender.isOn];
    self.enabledStatusLabel.text = sender.isOn ? @"Đang bật" : @"Đang tắt";
}

- (UIView *)liveEnableRow {
    UIView *row = [UIView new];
    UILabel *label = [UILabel new];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    label.text = @"VoiceTone Live";
    label.textColor = UIColor.whiteColor;
    label.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];

    UILabel *note = [UILabel new];
    note.translatesAutoresizingMaskIntoConstraints = NO;
    note.text = @"Thử nghiệm · Chưa xử lý micro";
    note.textColor = [UIColor colorWithWhite:0.68 alpha:1];
    note.font = [UIFont systemFontOfSize:11 weight:UIFontWeightRegular];

    UIStackView *labels = [[UIStackView alloc] initWithArrangedSubviews:@[label, note]];
    labels.translatesAutoresizingMaskIntoConstraints = NO;
    labels.axis = UILayoutConstraintAxisVertical;
    labels.spacing = 3;

    self.liveEnabledSwitch = [[UISwitch alloc] init];
    self.liveEnabledSwitch.translatesAutoresizingMaskIntoConstraints = NO;
    self.liveEnabledSwitch.onTintColor = [UIColor colorWithRed:0.58 green:0.34 blue:0.95 alpha:1];
    self.liveEnabledSwitch.on = [VCASettings isLiveEnabled];
    [self.liveEnabledSwitch addTarget:self action:@selector(liveToggleChanged:) forControlEvents:UIControlEventValueChanged];

    [row addSubview:labels];
    [row addSubview:self.liveEnabledSwitch];
    [NSLayoutConstraint activateConstraints:@[
        [row.heightAnchor constraintEqualToConstant:54],
        [labels.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:4],
        [labels.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [labels.trailingAnchor constraintLessThanOrEqualToAnchor:self.liveEnabledSwitch.leadingAnchor constant:-12],
        [self.liveEnabledSwitch.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-4],
        [self.liveEnabledSwitch.centerYAnchor constraintEqualToAnchor:row.centerYAnchor]
    ]];
    return row;
}

- (void)liveToggleChanged:(UISwitch *)sender {
    [VCASettings setLiveEnabled:sender.isOn];
    UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"VoiceTone Live"
        message:@"Trạng thái đã được lưu. Bộ xử lý đổi giọng micro trực tiếp chưa được tích hợp, nên công tắc này chưa thay đổi âm thanh trong game hoặc cuộc gọi."
        preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Đã hiểu" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (UIView *)sectionTitle:(NSString *)text {
    UILabel *label = [UILabel new];
    label.text = text;
    label.textColor = [UIColor colorWithWhite:0.72 alpha:1];
    label.font = [UIFont systemFontOfSize:11 weight:UIFontWeightBold];
    return label;
}

- (UIView *)sectionWithTitle:(NSString *)title subtitle:(NSString *)subtitle symbol:(NSString *)symbol color:(UIColor *)color action:(SEL)action {
    UIView *card = [self darkCard];
    UIButton *button = [UIButton buttonWithType:UIButtonTypeCustom];
    button.translatesAutoresizingMaskIntoConstraints = NO;
    [card addSubview:button];

    UIView *iconBox = [UIView new];
    iconBox.translatesAutoresizingMaskIntoConstraints = NO;
    iconBox.backgroundColor = [color colorWithAlphaComponent:0.20];
    iconBox.layer.cornerRadius = 10;

    UIImageView *icon = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:symbol]];
    icon.translatesAutoresizingMaskIntoConstraints = NO;
    icon.tintColor = color;
    [iconBox addSubview:icon];

    UILabel *name = [UILabel new];
    name.translatesAutoresizingMaskIntoConstraints = NO;
    name.text = title;
    name.textColor = UIColor.whiteColor;
    name.font = [UIFont systemFontOfSize:14 weight:UIFontWeightSemibold];

    UILabel *detail = [UILabel new];
    detail.translatesAutoresizingMaskIntoConstraints = NO;
    detail.text = subtitle;
    detail.textColor = [UIColor colorWithWhite:0.66 alpha:1];
    detail.font = [UIFont systemFontOfSize:11 weight:UIFontWeightRegular];
    detail.numberOfLines = 1;

    UIStackView *textStack = [[UIStackView alloc] initWithArrangedSubviews:@[name, detail]];
    textStack.translatesAutoresizingMaskIntoConstraints = NO;
    textStack.axis = UILayoutConstraintAxisVertical;
    textStack.spacing = 3;

    UILabel *arrow = [UILabel new];
    arrow.translatesAutoresizingMaskIntoConstraints = NO;
    arrow.text = @">";
    arrow.textColor = [UIColor colorWithWhite:0.55 alpha:1];
    arrow.font = [UIFont systemFontOfSize:19 weight:UIFontWeightMedium];

    [button addSubview:iconBox];
    [button addSubview:textStack];
    [button addSubview:arrow];

    [NSLayoutConstraint activateConstraints:@[
        [button.topAnchor constraintEqualToAnchor:card.topAnchor],
        [button.bottomAnchor constraintEqualToAnchor:card.bottomAnchor],
        [button.leadingAnchor constraintEqualToAnchor:card.leadingAnchor],
        [button.trailingAnchor constraintEqualToAnchor:card.trailingAnchor],
        [button.heightAnchor constraintEqualToConstant:60],
        [iconBox.leadingAnchor constraintEqualToAnchor:button.leadingAnchor constant:14],
        [iconBox.centerYAnchor constraintEqualToAnchor:button.centerYAnchor],
        [iconBox.widthAnchor constraintEqualToConstant:38],
        [iconBox.heightAnchor constraintEqualToConstant:38],
        [icon.centerXAnchor constraintEqualToAnchor:iconBox.centerXAnchor],
        [icon.centerYAnchor constraintEqualToAnchor:iconBox.centerYAnchor],
        [icon.widthAnchor constraintEqualToConstant:19],
        [icon.heightAnchor constraintEqualToConstant:19],
        [textStack.leadingAnchor constraintEqualToAnchor:iconBox.trailingAnchor constant:12],
        [textStack.centerYAnchor constraintEqualToAnchor:button.centerYAnchor],
        [textStack.trailingAnchor constraintLessThanOrEqualToAnchor:arrow.leadingAnchor constant:-10],
        [arrow.trailingAnchor constraintEqualToAnchor:button.trailingAnchor constant:-15],
        [arrow.centerYAnchor constraintEqualToAnchor:button.centerYAnchor]
    ]];

    if (action) [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return card;
}

- (UIView *)darkCard {
    UIView *view = [UIView new];
    view.backgroundColor = [UIColor colorWithRed:0.10 green:0.09 blue:0.15 alpha:0.94];
    view.layer.cornerRadius = 18;
    view.layer.borderWidth = 1;
    view.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.07].CGColor;
    return view;
}

- (void)openVoiceController {
    VCAVoiceController *controller = [[VCAVoiceController alloc] init];
    controller.title = @"Chọn giọng nữ";

    if (self.navigationController) {
        [self.navigationController pushViewController:controller animated:YES];
        return;
    }

    UINavigationController *navigation = [[UINavigationController alloc] initWithRootViewController:controller];
    navigation.modalPresentationStyle = UIModalPresentationFullScreen;
    [self presentViewController:navigation animated:YES completion:nil];
}

@end
