#import "VCAHomeController.h"
#import "VCASettings.h"
#import "VCAVoiceController.h"
#import "VoiceTone/ModelManager/VCAModelManager.h"
#import <math.h>
#import <QuartzCore/QuartzCore.h>
#import <os/log.h>

@interface VCAHomeController ()
@property (nonatomic, strong) CAGradientLayer *backgroundGradient;
@property (nonatomic, strong) UISwitch *enabledSwitch;
@property (nonatomic, strong) UILabel *enabledStatusLabel;
@property (nonatomic, strong) UISwitch *liveSwitch;
@property (nonatomic, strong) UILabel *liveStatusLabel;
@property (nonatomic, strong) UISlider *pitchSlider;
@property (nonatomic, strong) UISlider *indexSlider;
@property (nonatomic, strong) UISlider *protectSlider;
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
    self.liveSwitch.on = [VCASettings isLiveEnabled];
    NSString *modelPath = [VCASettings selectedRVCModelPath];
    NSError *probeError = nil;
    VCAModelMetadata *metadata = modelPath.length > 0
        ? [[VCAModelManager sharedManager] probeModelAtPath:modelPath error:&probeError]
        : nil;
    BOOL usableModel = metadata != nil;
    self.liveSwitch.enabled = usableModel;
    if (!usableModel) {
        self.liveStatusLabel.text = modelPath.length > 0 ? @"Model Invalid" : @"Model Missing";
    } else {
        NSString *engineState = [VCASettings rvcEngineState];
        self.liveStatusLabel.text = engineState.length > 0
            ? engineState : @"Ready";
    }
    self.pitchSlider.value = [VCASettings rvcPitch];
    self.indexSlider.value = [VCASettings rvcIndexRate];
    self.protectSlider.value = [VCASettings rvcProtect];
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
    UIView *ttsTitle = [self sectionTitle:@"GIỌNG ĐỌC TTS"];
    [stack addArrangedSubview:ttsTitle];
    [stack setCustomSpacing:8 afterView:ttsTitle];
    [stack addArrangedSubview:[self enableRow]];
    [stack addArrangedSubview:[self sectionWithTitle:@"Chọn giọng nữ" subtitle:@"Tự nhiên, Ngọt ngào, Trong trẻo, Dịu dàng" symbol:@"person.wave.2.fill" color:UIColor.systemPurpleColor action:@selector(openVoiceController)]];
    UIView *liveTitle = [self sectionTitle:@"LIVE VOICE"];
    [stack addArrangedSubview:liveTitle];
    [stack setCustomSpacing:8 afterView:liveTitle];
    [stack addArrangedSubview:[self liveVoiceRow]];
    [stack addArrangedSubview:[self rvcControlPanel]];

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

- (UIView *)liveVoiceRow {
    UIView *row = [UIView new];
    UILabel *label = [UILabel new];
    label.text = @"VoiceTone Live (micro)";
    label.textColor = UIColor.whiteColor;
    label.font = [UIFont systemFontOfSize:15 weight:UIFontWeightSemibold];

    self.liveStatusLabel = [UILabel new];
    self.liveStatusLabel.text = @"Model Missing";
    self.liveStatusLabel.textColor = [UIColor colorWithWhite:0.55 alpha:1];
    self.liveStatusLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightRegular];

    UIStackView *labels = [[UIStackView alloc] initWithArrangedSubviews:@[label, self.liveStatusLabel]];
    labels.translatesAutoresizingMaskIntoConstraints = NO;
    labels.axis = UILayoutConstraintAxisVertical;
    labels.spacing = 3;

    self.liveSwitch = [UISwitch new];
    self.liveSwitch.translatesAutoresizingMaskIntoConstraints = NO;
    self.liveSwitch.on = [VCASettings isLiveEnabled];
    self.liveSwitch.enabled = NO;
    self.liveSwitch.onTintColor = [UIColor colorWithRed:0.58 green:0.34 blue:0.95 alpha:1];
    [self.liveSwitch addTarget:self action:@selector(liveChanged:) forControlEvents:UIControlEventValueChanged];

    [row addSubview:labels];
    [row addSubview:self.liveSwitch];
    [NSLayoutConstraint activateConstraints:@[
        [row.heightAnchor constraintEqualToConstant:54],
        [labels.leadingAnchor constraintEqualToAnchor:row.leadingAnchor constant:4],
        [labels.centerYAnchor constraintEqualToAnchor:row.centerYAnchor],
        [labels.trailingAnchor constraintLessThanOrEqualToAnchor:self.liveSwitch.leadingAnchor constant:-12],
        [self.liveSwitch.trailingAnchor constraintEqualToAnchor:row.trailingAnchor constant:-4],
        [self.liveSwitch.centerYAnchor constraintEqualToAnchor:row.centerYAnchor]
    ]];
    return row;
}

- (void)liveChanged:(UISwitch *)sender {
    [VCASettings setLiveEnabled:sender.isOn];
    self.liveStatusLabel.text = sender.isOn ? @"Engine Initializing" : @"Engine Not Initialized";
}

- (UIView *)rvcControlPanel {
    UIView *card = [self darkCard];
    UIStackView *stack = [[UIStackView alloc] init];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 10;
    [card addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.topAnchor constraintEqualToAnchor:card.topAnchor constant:14],
        [stack.leadingAnchor constraintEqualToAnchor:card.leadingAnchor constant:14],
        [stack.trailingAnchor constraintEqualToAnchor:card.trailingAnchor constant:-14],
        [stack.bottomAnchor constraintEqualToAnchor:card.bottomAnchor constant:-14]
    ]];

    UILabel *title = [UILabel new];
    title.text = @"RVC PARAMETERS";
    title.textColor = [UIColor colorWithWhite:0.72 alpha:1];
    title.font = [UIFont systemFontOfSize:11 weight:UIFontWeightBold];
    [stack addArrangedSubview:title];

    [stack addArrangedSubview:[self parameterSlider:@"Pitch"
                                               value:[VCASettings rvcPitch]
                                                 min:-48.f
                                                 max:48.f
                                             action:@selector(pitchChanged:)]];
    [stack addArrangedSubview:[self parameterSlider:@"Index rate"
                                               value:[VCASettings rvcIndexRate]
                                                 min:0.f
                                                 max:1.f
                                             action:@selector(indexChanged:)]];
    [stack addArrangedSubview:[self parameterSlider:@"Protect"
                                               value:[VCASettings rvcProtect]
                                                 min:0.f
                                                 max:0.5f
                                             action:@selector(protectChanged:)]];

    UILabel *f0Label = [UILabel new];
    f0Label.text = @"F0 method";
    f0Label.textColor = UIColor.whiteColor;
    f0Label.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
    UISegmentedControl *f0 = [[UISegmentedControl alloc] initWithItems:@[@"Rolling", @"Full"]];
    f0.translatesAutoresizingMaskIntoConstraints = NO;
    f0.selectedSegmentIndex = [[VCASettings rvcF0Method] isEqualToString:@"full"] ? 1 : 0;
    [f0 addTarget:self action:@selector(f0Changed:) forControlEvents:UIControlEventValueChanged];
    UIStackView *f0Row = [[UIStackView alloc] initWithArrangedSubviews:@[f0Label, f0]];
    f0Row.axis = UILayoutConstraintAxisHorizontal;
    f0Row.distribution = UIStackViewDistributionFill;
    f0Row.spacing = 12;
    [f0.widthAnchor constraintEqualToConstant:190].active = YES;
    [stack addArrangedSubview:f0Row];
    return card;
}

- (UIView *)parameterSlider:(NSString *)title
                      value:(float)value
                        min:(float)min
                        max:(float)max
                      action:(SEL)action {
    UILabel *label = [UILabel new];
    label.text = title;
    label.textColor = UIColor.whiteColor;
    label.font = [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold];
    UISlider *slider = [UISlider new];
    slider.translatesAutoresizingMaskIntoConstraints = NO;
    slider.minimumValue = min;
    slider.maximumValue = max;
    slider.value = value;
    slider.tintColor = [UIColor colorWithRed:0.58 green:0.34 blue:0.95 alpha:1];
    [slider addTarget:self action:action forControlEvents:UIControlEventValueChanged];
    UIStackView *row = [[UIStackView alloc] initWithArrangedSubviews:@[label, slider]];
    row.translatesAutoresizingMaskIntoConstraints = NO;
    row.axis = UILayoutConstraintAxisHorizontal;
    row.spacing = 10;
    [slider.widthAnchor constraintGreaterThanOrEqualToConstant:150].active = YES;
    if ([title isEqualToString:@"Pitch"]) self.pitchSlider = slider;
    else if ([title isEqualToString:@"Index rate"]) self.indexSlider = slider;
    else if ([title isEqualToString:@"Protect"]) self.protectSlider = slider;
    return row;
}

- (void)pitchChanged:(UISlider *)sender {
    [VCASettings setRVCPitch:sender.value];
}

- (void)indexChanged:(UISlider *)sender {
    [VCASettings setRVCIndexRate:sender.value];
}

- (void)protectChanged:(UISlider *)sender {
    [VCASettings setRVCProtect:sender.value];
}

- (void)f0Changed:(UISegmentedControl *)sender {
    [VCASettings setRVCF0Method:sender.selectedSegmentIndex == 1 ? @"full" : @"rolling"];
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
