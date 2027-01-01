#import "VCAVoiceController.h"
#import "VCASettings.h"
#import "VoiceTone/ModelManager/VCAModelManager.h"
#import "VoiceTone/ModelManager/VCAPathHelper.h"
#import <AVFoundation/AVFoundation.h>
#import <QuartzCore/QuartzCore.h>
#import <UniformTypeIdentifiers/UniformTypeIdentifiers.h>

@interface VCAToneCard : UICollectionViewCell
@property (nonatomic, strong) UILabel *numberLabel;
@property (nonatomic, strong) UILabel *nameLabel;
@property (nonatomic, strong) UILabel *statusLabel;
@property (nonatomic, strong) UIView *radioOuter;
@property (nonatomic, strong) UIView *radioInner;
- (void)configureNumber:(NSString *)number name:(NSString *)name active:(BOOL)active;
@end

@implementation VCAToneCard

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.contentView.layer.cornerRadius = 20;
        self.contentView.layer.borderWidth = 1;
        self.contentView.layer.borderColor = [UIColor colorWithWhite:0.84 alpha:1].CGColor;
        self.contentView.backgroundColor = UIColor.whiteColor;
        self.contentView.layer.masksToBounds = NO;

        self.numberLabel = [UILabel new];
        self.numberLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightSemibold];
        self.nameLabel = [UILabel new];
        self.nameLabel.font = [UIFont systemFontOfSize:19 weight:UIFontWeightBold];
        self.nameLabel.numberOfLines = 1;
        self.nameLabel.adjustsFontSizeToFitWidth = YES;
        self.statusLabel = [UILabel new];
        self.statusLabel.font = [UIFont systemFontOfSize:11 weight:UIFontWeightSemibold];

        self.radioOuter = [UIView new];
        self.radioOuter.layer.cornerRadius = 10;
        self.radioOuter.layer.borderWidth = 1.5;
        self.radioOuter.translatesAutoresizingMaskIntoConstraints = NO;
        self.radioInner = [UIView new];
        self.radioInner.layer.cornerRadius = 5;
        self.radioInner.translatesAutoresizingMaskIntoConstraints = NO;
        [self.radioOuter addSubview:self.radioInner];

        UIStackView *text = [[UIStackView alloc] initWithArrangedSubviews:@[
            self.numberLabel, self.nameLabel, self.statusLabel
        ]];
        text.translatesAutoresizingMaskIntoConstraints = NO;
        text.axis = UILayoutConstraintAxisVertical;
        text.spacing = 8;
        [self.contentView addSubview:text];
        [self.contentView addSubview:self.radioOuter];

        [NSLayoutConstraint activateConstraints:@[
            [text.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:17],
            [text.leadingAnchor constraintEqualToAnchor:self.contentView.leadingAnchor constant:14],
            [text.trailingAnchor constraintLessThanOrEqualToAnchor:self.radioOuter.leadingAnchor constant:-6],
            [text.bottomAnchor constraintLessThanOrEqualToAnchor:self.contentView.bottomAnchor constant:-14],
            [self.radioOuter.topAnchor constraintEqualToAnchor:self.contentView.topAnchor constant:16],
            [self.radioOuter.trailingAnchor constraintEqualToAnchor:self.contentView.trailingAnchor constant:-14],
            [self.radioOuter.widthAnchor constraintEqualToConstant:20],
            [self.radioOuter.heightAnchor constraintEqualToConstant:20],
            [self.radioInner.centerXAnchor constraintEqualToAnchor:self.radioOuter.centerXAnchor],
            [self.radioInner.centerYAnchor constraintEqualToAnchor:self.radioOuter.centerYAnchor],
            [self.radioInner.widthAnchor constraintEqualToConstant:10],
            [self.radioInner.heightAnchor constraintEqualToConstant:10]
        ]];
    }
    return self;
}

- (void)configureNumber:(NSString *)number name:(NSString *)name active:(BOOL)active {
    self.numberLabel.text = number;
    self.nameLabel.text = name;
    self.statusLabel.text = active ? @"Đang chọn" : @"Profile TTS";

    if (active) {
        UIColor *cyan = [UIColor colorWithRed:0.20 green:0.88 blue:1 alpha:1];
        self.contentView.backgroundColor = [UIColor colorWithRed:0.035 green:0.045 blue:0.075 alpha:1];
        self.contentView.layer.borderColor = [cyan colorWithAlphaComponent:0.6].CGColor;
        self.contentView.layer.shadowColor = cyan.CGColor;
        self.contentView.layer.shadowOpacity = 0.18;
        self.contentView.layer.shadowRadius = 10;
        self.contentView.layer.shadowOffset = CGSizeZero;
        self.contentView.layer.masksToBounds = NO;
        self.numberLabel.textColor = [UIColor colorWithWhite:0.72 alpha:1];
        self.nameLabel.textColor = UIColor.whiteColor;
        self.statusLabel.textColor = cyan;
        self.radioOuter.layer.borderColor = cyan.CGColor;
        self.radioInner.backgroundColor = cyan;
    } else {
        self.contentView.backgroundColor = UIColor.whiteColor;
        self.contentView.layer.borderColor = [UIColor colorWithWhite:0.84 alpha:1].CGColor;
        self.contentView.layer.shadowOpacity = 0;
        self.numberLabel.textColor = [UIColor colorWithWhite:0.48 alpha:1];
        self.nameLabel.textColor = [UIColor colorWithWhite:0.10 alpha:1];
        self.statusLabel.textColor = [UIColor colorWithWhite:0.48 alpha:1];
        self.radioOuter.layer.borderColor = [UIColor colorWithWhite:0.72 alpha:1].CGColor;
        self.radioInner.backgroundColor = UIColor.clearColor;
    }
}
@end

@interface VCAVoiceController () <UICollectionViewDataSource, UICollectionViewDelegateFlowLayout,
                                   UIDocumentPickerDelegate>
@property (nonatomic, strong) UICollectionView *collectionView;
@property (nonatomic, strong) NSArray<NSDictionary *> *voices;
@property (nonatomic, copy) NSString *selectedVoiceKey;
@property (nonatomic, strong) AVSpeechSynthesizer *synthesizer;
@end

@implementation VCAVoiceController

static NSString * const VCAToneCellID = @"VCAToneCard";

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Chọn giọng nữ";
    self.view.backgroundColor = [UIColor colorWithWhite:0.96 alpha:1];
    self.synthesizer = [AVSpeechSynthesizer new];
    self.voices = @[
        @{@"key": @"nv1", @"number": @"Nữ 1", @"name": @"Tự nhiên", @"pitch": @1.10, @"rate": @0.50},
        @{@"key": @"nv2", @"number": @"Nữ 2", @"name": @"Ngọt ngào", @"pitch": @1.20, @"rate": @0.475},
        @{@"key": @"nv3", @"number": @"Nữ 3", @"name": @"Trong trẻo", @"pitch": @1.30, @"rate": @0.50},
        @{@"key": @"nv4", @"number": @"Nữ 4", @"name": @"Dịu dàng", @"pitch": @1.05, @"rate": @0.425}
    ];
    self.selectedVoiceKey = [VCASettings selectedVoiceKey];
    [self setupCollectionView];
    [self setupBottomBar];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    self.selectedVoiceKey = [VCASettings selectedVoiceKey];
    [self.collectionView reloadData];
}

- (void)dealloc {
    [self.synthesizer stopSpeakingAtBoundary:AVSpeechBoundaryImmediate];
}

- (void)setupCollectionView {
    UICollectionViewFlowLayout *layout = [UICollectionViewFlowLayout new];
    layout.minimumInteritemSpacing = 12;
    layout.minimumLineSpacing = 14;
    layout.sectionInset = UIEdgeInsetsMake(18, 16, 18, 16);
    self.collectionView = [[UICollectionView alloc] initWithFrame:CGRectZero collectionViewLayout:layout];
    self.collectionView.translatesAutoresizingMaskIntoConstraints = NO;
    self.collectionView.backgroundColor = UIColor.clearColor;
    self.collectionView.dataSource = self;
    self.collectionView.delegate = self;
    [self.collectionView registerClass:VCAToneCard.class forCellWithReuseIdentifier:VCAToneCellID];
    [self.view addSubview:self.collectionView];
    [NSLayoutConstraint activateConstraints:@[
        [self.collectionView.topAnchor constraintEqualToAnchor:self.view.safeAreaLayoutGuide.topAnchor],
        [self.collectionView.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [self.collectionView.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [self.collectionView.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor constant:-88]
    ]];
}

- (NSInteger)collectionView:(UICollectionView *)collectionView numberOfItemsInSection:(NSInteger)section {
    return self.voices.count;
}

- (__kindof UICollectionViewCell *)collectionView:(UICollectionView *)collectionView cellForItemAtIndexPath:(NSIndexPath *)indexPath {
    VCAToneCard *cell = [collectionView dequeueReusableCellWithReuseIdentifier:VCAToneCellID forIndexPath:indexPath];
    NSDictionary *voice = self.voices[indexPath.item];
    [cell configureNumber:voice[@"number"] name:voice[@"name"] active:[voice[@"key"] isEqualToString:self.selectedVoiceKey]];
    return cell;
}

- (CGSize)collectionView:(UICollectionView *)collectionView layout:(UICollectionViewLayout *)layout sizeForItemAtIndexPath:(NSIndexPath *)indexPath {
    CGFloat width = (collectionView.bounds.size.width - 32 - 12) / 2.0;
    return CGSizeMake(width, 145);
}

- (void)collectionView:(UICollectionView *)collectionView didSelectItemAtIndexPath:(NSIndexPath *)indexPath {
    NSDictionary *voice = self.voices[indexPath.item];
    self.selectedVoiceKey = voice[@"key"];
    [VCASettings setSelectedVoiceKey:self.selectedVoiceKey];
    [collectionView reloadData];
}

- (void)setupBottomBar {
    UIView *bar = [UIView new];
    bar.translatesAutoresizingMaskIntoConstraints = NO;
    bar.backgroundColor = UIColor.whiteColor;
    bar.layer.shadowColor = UIColor.blackColor.CGColor;
    bar.layer.shadowOpacity = 0.08;
    bar.layer.shadowRadius = 10;
    bar.layer.shadowOffset = CGSizeMake(0, -2);
    [self.view addSubview:bar];

    UIImageView *wave = [[UIImageView alloc] initWithImage:[UIImage systemImageNamed:@"waveform"]];
    wave.translatesAutoresizingMaskIntoConstraints = NO;
    wave.tintColor = UIColor.systemPurpleColor;
    UILabel *listening = [UILabel new];
    listening.translatesAutoresizingMaskIntoConstraints = NO;
    listening.text = @"Đang nghe";
    listening.font = [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
    listening.textColor = [UIColor colorWithWhite:0.2 alpha:1];

    UIStackView *left = [[UIStackView alloc] initWithArrangedSubviews:@[wave, listening]];
    left.translatesAutoresizingMaskIntoConstraints = NO;
    left.axis = UILayoutConstraintAxisVertical;
    left.alignment = UIStackViewAlignmentCenter;
    left.spacing = 5;
    [bar addSubview:left];

    UIButton *hello = [self testButton:@"Xin chào" action:@selector(playHello)];
    UIButton *wait = [self testButton:@"Đợi chút" action:@selector(playWait)];
    UIStackView *buttons = [[UIStackView alloc] initWithArrangedSubviews:@[hello, wait]];
    buttons.translatesAutoresizingMaskIntoConstraints = NO;
    buttons.axis = UILayoutConstraintAxisHorizontal;
    buttons.spacing = 8;
    [bar addSubview:buttons];

    UIButton *rvc = [self testButton:@"Chọn RVC" action:@selector(selectRVCModel)];
    rvc.translatesAutoresizingMaskIntoConstraints = NO;
    [bar addSubview:rvc];

    [NSLayoutConstraint activateConstraints:@[
        [bar.leadingAnchor constraintEqualToAnchor:self.view.leadingAnchor],
        [bar.trailingAnchor constraintEqualToAnchor:self.view.trailingAnchor],
        [bar.bottomAnchor constraintEqualToAnchor:self.view.bottomAnchor],
        [bar.heightAnchor constraintEqualToConstant:88],
        [left.leadingAnchor constraintEqualToAnchor:bar.leadingAnchor constant:17],
        [left.centerYAnchor constraintEqualToAnchor:bar.centerYAnchor constant:-2],
        [wave.widthAnchor constraintEqualToConstant:27],
        [wave.heightAnchor constraintEqualToConstant:22],
        [rvc.leadingAnchor constraintEqualToAnchor:left.trailingAnchor constant:10],
        [rvc.centerYAnchor constraintEqualToAnchor:bar.centerYAnchor constant:-2],
        [rvc.widthAnchor constraintEqualToConstant:82],
        [rvc.heightAnchor constraintEqualToConstant:34],
        [buttons.trailingAnchor constraintEqualToAnchor:bar.trailingAnchor constant:-13],
        [buttons.centerYAnchor constraintEqualToAnchor:bar.centerYAnchor constant:-2]
    ]];
}

- (UIButton *)testButton:(NSString *)title action:(SEL)action {
    UIButton *button = [UIButton buttonWithType:UIButtonTypeSystem];
    [button setTitle:title forState:UIControlStateNormal];
    [button setTitleColor:UIColor.systemPurpleColor forState:UIControlStateNormal];
    button.titleLabel.font = [UIFont systemFontOfSize:12 weight:UIFontWeightBold];
    button.backgroundColor = [UIColor colorWithRed:0.94 green:0.91 blue:1 alpha:1];
    button.layer.cornerRadius = 17;
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}

- (void)speak:(NSString *)text {
    if (![VCASettings isEnabled]) {
        UIAlertController *alert = [UIAlertController alertControllerWithTitle:@"Voice Tone đang tắt"
                                                                       message:@"Hãy bật Voice Tone trước khi thử giọng."
                                                                preferredStyle:UIAlertControllerStyleAlert];
        [alert addAction:[UIAlertAction actionWithTitle:@"Đóng" style:UIAlertActionStyleDefault handler:nil]];
        [self presentViewController:alert animated:YES completion:nil];
        return;
    }

    NSDictionary *voice = nil;
    for (NSDictionary *candidate in self.voices) {
        if ([candidate[@"key"] isEqualToString:self.selectedVoiceKey]) {
            voice = candidate;
            break;
        }
    }
    if (!voice) voice = self.voices.lastObject;

    [self.synthesizer stopSpeakingAtBoundary:AVSpeechBoundaryImmediate];
    AVSpeechUtterance *utterance = [[AVSpeechUtterance alloc] initWithString:text];
    AVSpeechSynthesisVoice *languageVoice = [AVSpeechSynthesisVoice voiceWithLanguage:@"vi-VN"];
    if (languageVoice) utterance.voice = languageVoice;
    utterance.pitchMultiplier = [voice[@"pitch"] floatValue];
    utterance.rate = [voice[@"rate"] floatValue];
    [self.synthesizer speakUtterance:utterance];
}

- (void)playHello {
    [self speak:@"Xin chào, rất vui được gặp bạn."];
}

- (void)playWait {
    [self speak:@"Đợi chút nhé, tôi sẽ quay lại ngay."];
}

- (void)selectRVCModel {
    NSString *selected = [VCASettings selectedRVCModelPath];
    NSArray<NSString *> *models =
        [[VCAModelManager sharedManager] scanModelsInDirectory:[VCAPathHelper voiceToneModelsURL]];

    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:@"Chọn mô hình RVC"
                                            message:models.count == 0
                                                ? @"Chưa có model RVC hợp lệ trong thư mục VoiceTone Models."
                                                : @"Chỉ model được probe thành công mới có thể được chọn."
                                     preferredStyle:UIAlertControllerStyleActionSheet];
    for (NSString *path in models) {
        NSError *error = nil;
        VCAModelMetadata *metadata =
            [[VCAModelManager sharedManager] probeModelAtPath:path error:&error];
        NSString *title = metadata
            ? [NSString stringWithFormat:@"%@ — %@", metadata.name, metadata.compatibility]
            : [path.lastPathComponent stringByAppendingString:@" — Model Invalid"];
        UIAlertAction *action =
            [UIAlertAction actionWithTitle:title
                                     style:UIAlertActionStyleDefault
                                   handler:^(UIAlertAction * _Nonnull) {
                if (metadata) {
                    [VCASettings setSelectedRVCModelPath:path];
                    [VCASettings setRVCEngineState:@"Engine Not Initialized"];
                } else {
                    [VCASettings setSelectedRVCModelPath:nil];
                    [VCASettings setLiveEnabled:NO];
                    [VCASettings setRVCEngineState:@"Model Invalid"];
                }
            }];
        [alert addAction:action];
    }
    if (selected.length > 0) {
        [alert addAction:[UIAlertAction actionWithTitle:@"Bỏ chọn mô hình"
                                                  style:UIAlertActionStyleDestructive
                                                handler:^(UIAlertAction * _Nonnull) {
            [VCASettings setSelectedRVCModelPath:nil];
            [VCASettings setLiveEnabled:NO];
            [VCASettings setRVCEngineState:@"Model Missing"];
        }]];
    }
    [alert addAction:[UIAlertAction actionWithTitle:@"Nhập file .pth"
                                              style:UIAlertActionStyleDefault
                                            handler:^(UIAlertAction * _Nonnull) {
        UIDocumentPickerViewController *picker;
        if (@available(iOS 14.0, *)) {
            picker = [[UIDocumentPickerViewController alloc]
                      initForOpeningContentTypes:@[[UTType importedFromData:@"public.data"]]
                      asCopy:YES];
        } else {
            picker = [[UIDocumentPickerViewController alloc]
                      initWithDocumentTypes:@[@"public.data"] inMode:UIDocumentPickerModeImport];
        }
        picker.delegate = self;
        [self presentViewController:picker animated:YES completion:nil];
    }]];
    [alert addAction:[UIAlertAction actionWithTitle:@"Đóng"
                                              style:UIAlertActionStyleCancel
                                            handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

- (void)documentPicker:(UIDocumentPickerViewController *)controller
didPickDocumentsAtURLs:(NSArray<NSURL *> *)urls {
    NSURL *url = urls.firstObject;
    if (!url || ![url.pathExtension.lowercaseString isEqualToString:@"pth"]) {
        [self showRVCImportError:@"Chỉ hỗ trợ file mô hình RVC .pth."];
        return;
    }

    NSError *error = nil;
    if (![VCAPathHelper ensureVoiceToneDirectoriesWithError:&error]) {
        [self showRVCImportError:error.localizedDescription ?: @"Không thể tạo thư mục VoiceTone."];
        return;
    }
    NSURL *models = [VCAPathHelper voiceToneModelsURL];
    NSURL *destination = [models URLByAppendingPathComponent:url.lastPathComponent];
    BOOL isStarted = [url startAccessingSecurityScopedResource];
    BOOL copied = [NSFileManager.defaultManager copyItemAtURL:url
                                                        toURL:destination
                                                        error:&error];
    if (copied) {
        NSURL *sourceDirectory = url.URLByDeletingLastPathComponent;
        NSDirectoryEnumerator *enumerator =
            [NSFileManager.defaultManager enumeratorAtURL:sourceDirectory
                              includingPropertiesForKeys:nil
                                                 options:NSDirectoryEnumerationSkipsHiddenFiles
                                            errorHandler:nil];
        for (NSURL *source in enumerator) {
            NSString *name = source.lastPathComponent.lowercaseString;
            BOOL dependency = [name hasSuffix:@".pt"] ||
                              [name containsString:@"hubert"] ||
                              [name containsString:@"rmvpe"] ||
                              [name containsString:@"astraf0"] ||
                              [name hasSuffix:@".index"];
            if (!dependency) continue;
            NSURL *dependencyDestination =
                [models URLByAppendingPathComponent:source.lastPathComponent];
            [NSFileManager.defaultManager removeItemAtURL:dependencyDestination error:nil];
            [NSFileManager.defaultManager copyItemAtURL:source
                                                  toURL:dependencyDestination
                                                  error:nil];
        }
    }
    if (isStarted) [url stopAccessingSecurityScopedResource];
    if (!copied) {
        [self showRVCImportError:error.localizedDescription ?: @"Không thể nhập mô hình."];
        return;
    }

    VCAModelMetadata *metadata =
        [[VCAModelManager sharedManager] probeModelAtPath:destination.path error:&error];
    if (!metadata) {
        [self showRVCImportError:error.localizedDescription ?: @"Model .pth không được RVC engine hỗ trợ."];
        return;
    }
    [VCASettings setSelectedRVCModelPath:destination.path];
    [VCASettings setRVCEngineState:@"Engine Not Initialized"];
}

- (void)showRVCImportError:(NSString *)message {
    UIAlertController *alert =
        [UIAlertController alertControllerWithTitle:@"Không thể nhập mô hình"
                                            message:message
                                     preferredStyle:UIAlertControllerStyleAlert];
    [alert addAction:[UIAlertAction actionWithTitle:@"Đóng" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:alert animated:YES completion:nil];
}

@end
