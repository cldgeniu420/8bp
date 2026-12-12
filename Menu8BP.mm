#import "Menu8BP.h"
#import "Config8BP.h"
#import "LicenseCrypto.h"
#import "TargetResolver8BP.h"

@implementation MenuViewController8BP

- (instancetype)init {
    return [super initWithStyle:UITableViewStyleInsetGrouped];
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"8BP 420 Menu";
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    self.view.backgroundColor = [UIColor colorWithRed:0.05 green:0.06 blue:0.08 alpha:1.0];

    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemDone
                                                                                           target:self
                                                                                           action:@selector(closeTapped)];
    [LicenseManager8BP.shared refreshTrustedNetworkTimeWithCompletion:^(BOOL ok, int64_t utc) {
        [self.tableView reloadData];
    }];
}

- (void)closeTapped {
    [self dismissViewControllerAnimated:YES completion:nil];
}

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tableView {
    return [LicenseManager8BP.shared isUnlocked] ? 4 : 2;
}

- (NSString *)tableView:(UITableView *)tableView titleForHeaderInSection:(NSInteger)section {
    if (section == 0) return @"Telegram Serverless License";
    if (![LicenseManager8BP.shared isUnlocked]) return @"Binary Diagnostics";
    if (section == 1) return @"ESP & Trajectory Prediction";
    if (section == 2) return @"Auto-Play & Shot Solver";
    return @"Table Calibration & Binary Diagnostics";
}

- (NSInteger)tableView:(UITableView *)tableView numberOfRowsInSection:(NSInteger)section {
    if (section == 0) return 3;
    if (![LicenseManager8BP.shared isUnlocked]) return 2;
    if (section == 1) return 11;
    if (section == 2) return 4;
    return 5;
}

- (UISwitch *)makeSwitchOn:(BOOL)on tag:(NSInteger)tag {
    UISwitch *sw = [[UISwitch alloc] init];
    sw.on = on;
    sw.tag = tag;
    sw.onTintColor = [UIColor colorWithRed:0.0 green:0.82 blue:0.95 alpha:1.0];
    [sw addTarget:self action:@selector(switchToggled:) forControlEvents:UIControlEventValueChanged];
    return sw;
}

- (UITableViewCell *)tableView:(UITableView *)tableView cellForRowAtIndexPath:(NSIndexPath *)indexPath {
    UITableViewCell *cell = [[UITableViewCell alloc] initWithStyle:UITableViewCellStyleSubtitle reuseIdentifier:nil];
    cell.detailTextLabel.textColor = [UIColor secondaryLabelColor];
    Config8BP *cfg = Config8BP.shared;

    if (indexPath.section == 0) {
        LicenseStatus8BP *st = [LicenseManager8BP.shared currentStatus];
        if (indexPath.row == 0) {
            cell.textLabel.text = st.valid ? @"Status: UNLOCKED" : @"Status: LOCKED";
            cell.textLabel.textColor = st.valid ? [UIColor systemGreenColor] : [UIColor systemRedColor];
            cell.detailTextLabel.text = st.message;
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
        } else if (indexPath.row == 1) {
            cell.textLabel.text = [NSString stringWithFormat:@"Device HWID: %@", st.hwid];
            cell.detailTextLabel.text = @"Tap to copy HWID and send to Telegram bot";
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        } else {
            cell.textLabel.text = st.valid ? @"Replace / Clear License Key" : @"Enter License Key (8BP420-...)";
            cell.detailTextLabel.text = @"Signed ECDSA P-256 key from Telegram Serverless bot";
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        }
        return cell;
    }

    if (![LicenseManager8BP.shared isUnlocked]) {
        if (indexPath.row == 0) {
            cell.textLabel.text = @"Copy 8BP Binary Diagnostics";
            cell.detailTextLabel.text = [NSString stringWithFormat:@"Version: %@ | Offsets: UNRESOLVED", TargetResolver8BP.shared.appVersion];
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        } else {
            cell.textLabel.text = @"Sync Trusted UTC Time";
            cell.detailTextLabel.text = @"Verify time via HTTPS Date header";
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
        }
        return cell;
    }

    if (indexPath.section == 1) {
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        switch (indexPath.row) {
            case 0: cell.textLabel.text = @"Master ESP Overlay"; cell.detailTextLabel.text = @"Render guidelines & solver overlay"; cell.accessoryView = [self makeSwitchOn:cfg.espEnabled tag:100]; break;
            case 1: cell.textLabel.text = @"Extended Laser Guideline"; cell.detailTextLabel.text = @"Draw cue-ball ray path"; cell.accessoryView = [self makeSwitchOn:cfg.showGuideline tag:101]; break;
            case 2:
                cell.selectionStyle = UITableViewCellSelectionStyleDefault;
                cell.textLabel.text = [NSString stringWithFormat:@"Cushion Bounces: %ld", (long)cfg.maxCushionBounces];
                cell.detailTextLabel.text = @"Tap to cycle 1 -> 4 rail reflections";
                cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
                break;
            case 3: cell.textLabel.text = @"Ghost Ball Impact Circle"; cell.detailTextLabel.text = @"Show exact cue-ball contact position"; cell.accessoryView = [self makeSwitchOn:cfg.showGhostBall tag:103]; break;
            case 4: cell.textLabel.text = @"Object Ball Prediction"; cell.detailTextLabel.text = @"Draw struck ball trajectory"; cell.accessoryView = [self makeSwitchOn:cfg.showObjectTrajectory tag:104]; break;
            case 5: cell.textLabel.text = @"Object Ball Rail Rebound"; cell.detailTextLabel.text = @"Predict bank-shot rebound after cushion"; cell.accessoryView = [self makeSwitchOn:cfg.showObjectRebound tag:105]; break;
            case 6: cell.textLabel.text = @"Cue Tangent Deflection"; cell.detailTextLabel.text = @"90-degree stun path after impact"; cell.accessoryView = [self makeSwitchOn:cfg.showTangentDeflection tag:106]; break;
            case 7: cell.textLabel.text = @"Scratch-in-Pocket Alert"; cell.detailTextLabel.text = @"Highlight red if cue ball risks potting"; cell.accessoryView = [self makeSwitchOn:cfg.showScratchWarning tag:107]; break;
            case 8: cell.textLabel.text = @"Pocket Target Rings"; cell.detailTextLabel.text = @"Draw capture radius around all 6 pockets"; cell.accessoryView = [self makeSwitchOn:cfg.showPocketRings tag:108]; break;
            case 9: cell.textLabel.text = @"Best-Shot Recommendation Line"; cell.detailTextLabel.text = @"Highlight highest-scoring shot automatically"; cell.accessoryView = [self makeSwitchOn:cfg.showBestShotOverlay tag:109]; break;
            default: {
                NSArray *names = @[@"Neon Cyan", @"Apple Pink", @"Emerald", @"Gold"];
                cell.selectionStyle = UITableViewCellSelectionStyleDefault;
                cell.textLabel.text = [NSString stringWithFormat:@"Color Theme: %@", names[cfg.colorPresetIndex % 4]];
                cell.detailTextLabel.text = @"Tap to switch ESP color preset";
                cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
                break;
            }
        }
        return cell;
    }

    if (indexPath.section == 2) {
        cell.selectionStyle = UITableViewCellSelectionStyleNone;
        switch (indexPath.row) {
            case 0:
                cell.textLabel.text = @"Auto-Play Engine";
                cell.detailTextLabel.text = TargetResolver8BP.shared.memoryOffsetsResolved
                    ? @"Memory bound: automatic aiming enabled"
                    : @"Offsets UNRESOLVED — running Shot Advisor + Power Gauge only";
                cell.accessoryView = [self makeSwitchOn:cfg.autoPlayEnabled tag:200];
                break;
            case 1: cell.textLabel.text = @"Allow 1-Rail Bank Shots"; cell.detailTextLabel.text = @"Include cushion bank shots in solver"; cell.accessoryView = [self makeSwitchOn:cfg.allowBankShots tag:201]; break;
            case 2: cell.textLabel.text = @"Show Recommended Power %"; cell.detailTextLabel.text = @"Display optimal shot power in HUD"; cell.accessoryView = [self makeSwitchOn:cfg.showPowerGauge tag:202]; break;
            default: {
                NSString *grp = (cfg.targetGroupFilter == 1) ? @"Solids" : (cfg.targetGroupFilter == 2 ? @"Stripes" : (cfg.targetGroupFilter == 3 ? @"8-Ball" : @"All Balls"));
                cell.selectionStyle = UITableViewCellSelectionStyleDefault;
                cell.textLabel.text = [NSString stringWithFormat:@"Solver Target Group: %@", grp];
                cell.detailTextLabel.text = @"Tap to cycle All / Solids / Stripes / 8-Ball";
                cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
                break;
            }
        }
        return cell;
    }

    // Section 3: Calibration & Diagnostics
    switch (indexPath.row) {
        case 0:
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            cell.textLabel.text = @"Table Calibration Mode (TL/BR)";
            cell.detailTextLabel.text = @"Drag red TL & BR corners onto cushion edges";
            cell.accessoryView = [self makeSwitchOn:cfg.calibrationMode tag:300];
            break;
        case 1:
            cell.selectionStyle = UITableViewCellSelectionStyleNone;
            cell.textLabel.text = @"Interactive Cue/Ball Handles";
            cell.detailTextLabel.text = @"Draggable C / A / B handles for visual ESP";
            cell.accessoryView = [self makeSwitchOn:cfg.interactiveHandlesEnabled tag:301];
            break;
        case 2:
            cell.textLabel.text = @"Reset Table Calibration";
            cell.detailTextLabel.text = @"Restore default landscape table bounds";
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            break;
        case 3:
            cell.textLabel.text = @"Copy 8BP Binary Diagnostics";
            cell.detailTextLabel.text = [NSString stringWithFormat:@"v%@ • Copy UUID, slide & classes", TargetResolver8BP.shared.appVersion];
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            break;
        default:
            cell.textLabel.text = @"Reset All 420 Settings";
            cell.textLabel.textColor = [UIColor systemRedColor];
            cell.detailTextLabel.text = @"Keep license key, reset ESP & solver defaults";
            cell.accessoryType = UITableViewCellAccessoryDisclosureIndicator;
            break;
    }
    return cell;
}

- (void)switchToggled:(UISwitch *)sw {
    Config8BP *cfg = Config8BP.shared;
    switch (sw.tag) {
        case 100: cfg.espEnabled = sw.isOn; break;
        case 101: cfg.showGuideline = sw.isOn; break;
        case 103: cfg.showGhostBall = sw.isOn; break;
        case 104: cfg.showObjectTrajectory = sw.isOn; break;
        case 105: cfg.showObjectRebound = sw.isOn; break;
        case 106: cfg.showTangentDeflection = sw.isOn; break;
        case 107: cfg.showScratchWarning = sw.isOn; break;
        case 108: cfg.showPocketRings = sw.isOn; break;
        case 109: cfg.showBestShotOverlay = sw.isOn; break;
        case 200: cfg.autoPlayEnabled = sw.isOn; break;
        case 201: cfg.allowBankShots = sw.isOn; break;
        case 202: cfg.showPowerGauge = sw.isOn; break;
        case 300: cfg.calibrationMode = sw.isOn; break;
        case 301: cfg.interactiveHandlesEnabled = sw.isOn; break;
        default: break;
    }
}

- (void)tableView:(UITableView *)tableView didSelectRowAtIndexPath:(NSIndexPath *)indexPath {
    [tableView deselectRowAtIndexPath:indexPath animated:YES];
    Config8BP *cfg = Config8BP.shared;

    if (indexPath.section == 0) {
        if (indexPath.row == 1) {
            NSString *hwid = [LicenseManager8BP.shared deviceHWID];
            [UIPasteboard generalPasteboard].string = hwid;
            [self showAlert:@"HWID Copied" msg:[NSString stringWithFormat:@"Send this command to your Telegram Serverless bot:\n/key %@", hwid]];
        } else if (indexPath.row == 2) {
            UIAlertController *ac = [UIAlertController alertControllerWithTitle:@"Activate 8BP 420 Key"
                                                                        message:@"Paste the signed 8BP420-... key from your Telegram bot."
                                                                 preferredStyle:UIAlertControllerStyleAlert];
            [ac addTextFieldWithConfigurationHandler:^(UITextField *tf) {
                tf.placeholder = @"8BP420-...";
                tf.autocorrectionType = UITextAutocorrectionTypeNo;
                tf.autocapitalizationType = UITextAutocapitalizationTypeNone;
            }];
            [ac addAction:[UIAlertAction actionWithTitle:@"Cancel" style:UIAlertActionStyleCancel handler:nil]];
            if ([LicenseManager8BP.shared isUnlocked]) {
                [ac addAction:[UIAlertAction actionWithTitle:@"Clear Key" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *a) {
                    [LicenseManager8BP.shared clearSavedKey];
                    [self.tableView reloadData];
                }]];
            }
            [ac addAction:[UIAlertAction actionWithTitle:@"Activate" style:UIAlertActionStyleDefault handler:^(UIAlertAction *a) {
                NSString *key = ac.textFields.firstObject.text ?: @"";
                LicenseStatus8BP *st = [LicenseManager8BP.shared activateKey:key];
                [self.tableView reloadData];
                [self showAlert:(st.valid ? @"Activated" : @"Activation Failed") msg:st.message];
            }]];
            [self presentViewController:ac animated:YES completion:nil];
        }
        return;
    }

    if (![LicenseManager8BP.shared isUnlocked]) {
        if (indexPath.row == 0) {
            [UIPasteboard generalPasteboard].string = [TargetResolver8BP.shared buildBinaryDiagnosticReport];
            [self showAlert:@"Diagnostics Copied" msg:@"Paste the diagnostic report so exact offsets for this IPA build can be bound."];
        } else {
            [LicenseManager8BP.shared refreshTrustedNetworkTimeWithCompletion:^(BOOL ok, int64_t utc) {
                [self showAlert:(ok ? @"Time Synced" : @"Sync Failed")
                            msg:(ok ? [NSString stringWithFormat:@"Trusted UTC: %lld", utc] : @"Could not reach HTTPS Date header.")];
                [self.tableView reloadData];
            }];
        }
        return;
    }

    if (indexPath.section == 1) {
        if (indexPath.row == 2) {
            cfg.maxCushionBounces = (cfg.maxCushionBounces % 4) + 1;
            [self.tableView reloadData];
        } else if (indexPath.row == 10) {
            cfg.colorPresetIndex = (cfg.colorPresetIndex + 1) % 4;
            [self.tableView reloadData];
        }
    } else if (indexPath.section == 2 && indexPath.row == 3) {
        NSInteger cur = cfg.targetGroupFilter;
        cfg.targetGroupFilter = (cur == -1) ? 1 : (cur == 1 ? 2 : (cur == 2 ? 3 : -1));
        [self.tableView reloadData];
    } else if (indexPath.section == 3) {
        if (indexPath.row == 2) {
            [cfg resetTableCalibration];
            [self showAlert:@"Calibration Reset" msg:@"Table bounds restored to defaults."];
        } else if (indexPath.row == 3) {
            [UIPasteboard generalPasteboard].string = [TargetResolver8BP.shared buildBinaryDiagnosticReport];
            [self showAlert:@"Diagnostics Copied" msg:@"8 Ball Pool binary diagnostics copied to clipboard."];
        } else if (indexPath.row == 4) {
            [cfg resetAllDefaults];
            [self.tableView reloadData];
        }
    }
}

- (void)showAlert:(NSString *)title msg:(NSString *)msg {
    UIAlertController *ac = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleAlert];
    [ac addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:nil]];
    [self presentViewController:ac animated:YES completion:nil];
}

@end
