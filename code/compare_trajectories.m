function compare_trajectories(d)
if nargin<1, d=2; end
paths=study_paths(d);

% Part B: - Trajectory-level, event-level, and trial-level validation
%          - Summary metrics and publication-useful plots
% Expected detector inputs/outputs are aligned to the detector currently used.


% ===================== USER PATHS =====================
manual_input_csv = paths.manual;
auto_input_csv = paths.auto;
manual_bouts_csv = paths.mb;
auto_bouts_csv = paths.ab;
manual_trial_csv = paths.mt;
auto_trial_csv = paths.at;
out_dir = fullfile(paths.out,'Comparisons');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end

% ===================== LOAD TABLES =====================
Tm = readtable(manual_input_csv);
Ta = readtable(auto_input_csv);
Bm = readtable(manual_bouts_csv);
Ba = readtable(auto_bouts_csv);
Rm = readtable(manual_trial_csv);
Ra = readtable(auto_trial_csv);

% ===================== TRAJECTORY-LEVEL =====================
% Match measurements by unique acquisition time. Each row must have a mask.
cols={'time_s','burrow_smooth_mm','dBurrow_dt_mmps','mask_detected'};
assert(all(ismember(cols,Tm.Properties.VariableNames)) && all(ismember(cols,Ta.Properties.VariableNames)), ...
    'Both inputs require time, depth, rate and detection flags.');
Tm=sortrows(Tm,'time_s'); Ta=sortrows(Ta,'time_s');
assert(~isempty(Tm) && all(isfinite(Tm.time_s)) && all(diff(Tm.time_s)>0) && ...
    isequal(Tm.time_s,Ta.time_s),'Missing, duplicate or unmatched times.');
assert(all(ismember(Tm.mask_detected,[0 1])) && all(ismember(Ta.mask_detected,[0 1])), ...
    'Both detection flags must be binary.');
J=table(Tm.time_s,Tm.burrow_smooth_mm,Ta.burrow_smooth_mm, ...
    Tm.dBurrow_dt_mmps,Ta.dBurrow_dt_mmps,Tm.mask_detected,Ta.mask_detected, ...
    'VariableNames',{'time_s','burrow_manual','burrow_auto','dBurrow_manual','dBurrow_auto','det_manual','det_auto'});

validBurrow = isfinite(J.burrow_manual) & isfinite(J.burrow_auto);
validRate   = isfinite(J.dBurrow_manual) & isfinite(J.dBurrow_auto);
errBurrow   = J.burrow_auto(validBurrow) - J.burrow_manual(validBurrow);
errRate     = J.dBurrow_auto(validRate)   - J.dBurrow_manual(validRate);

pearson_burrow = safe_corr(J.burrow_manual(validBurrow), J.burrow_auto(validBurrow));
ccc_burrow     = lin_ccc(J.burrow_manual(validBurrow), J.burrow_auto(validBurrow));
[ba_bias, ba_sd, ba_upper, ba_lower] = bland_altman_stats(J.burrow_manual(validBurrow), J.burrow_auto(validBurrow)); %#ok<ASGLU>

trajMetrics = table( ...
    ["n_points";"rmse_burrow_mm";"mae_burrow_mm";"bias_burrow_mm";"max_abs_burrow_mm"; ...
     "pearson_burrow";"lin_ccc_burrow";"rmse_rate_mmps";"mae_rate_mmps";"bias_rate_mmps"; ...
     "mask_agreement_fraction";"bland_altman_bias_mm";"bland_altman_upper_loa_mm";"bland_altman_lower_loa_mm"], ...
    [sum(validBurrow); safe_rmse(errBurrow); safe_mean(abs(errBurrow)); safe_mean(errBurrow); ...
     safe_max(abs(errBurrow)); pearson_burrow; ccc_burrow; ...
     safe_rmse(errRate); safe_mean(abs(errRate)); safe_mean(errRate); ...
     safe_mean(double(J.det_manual == J.det_auto)); ba_bias; ba_upper; ba_lower], ...
    'VariableNames', {'metric','value'});
writetable(trajMetrics, fullfile(out_dir, 'trajectory_summary_metrics.csv'));

% ===================== EVENT-LEVEL =====================
requiredBoutCols = {'bout_type','start_time_min','end_time_min','duration_min'};
assert(all(ismember(requiredBoutCols, Bm.Properties.VariableNames)), 'Manual bouts table missing required columns.');
assert(all(ismember(requiredBoutCols, Ba.Properties.VariableNames)), 'Auto bouts table missing required columns.');
Bm.bout_type = string(Bm.bout_type);
Ba.bout_type = string(Ba.bout_type);
[eventSummary, matchTable] = compare_event_tables(Bm, Ba);
writetable(eventSummary, fullfile(out_dir, 'event_summary_metrics.csv'));
writetable(matchTable, fullfile(out_dir, 'event_match_table.csv'));

% ===================== TRIAL-LEVEL CONTINUOUS =====================
trialContinuousCompare = compare_trial_tables(Rm, Ra);
writetable(trialContinuousCompare, fullfile(out_dir, 'trial_metric_comparison.csv'));

% ===================== TRIAL-LEVEL BINARY =====================
binaryLabelMetrics = compare_trial_binary_labels(Rm, Ra);
writetable(binaryLabelMetrics, fullfile(out_dir, 'trial_binary_label_agreement.csv'));

% ===================== MASTER SUMMARY =====================
summaryOut = [ ...
    table(repmat("trajectory", height(trajMetrics), 1), string(trajMetrics.metric), trajMetrics.value, ...
        'VariableNames', {'section','metric','value'}); ...
    table(repmat("event", height(eventSummary), 1), string(eventSummary.metric), eventSummary.value, ...
        'VariableNames', {'section','metric','value'}); ...
    table(repmat("trial_binary", height(binaryLabelMetrics), 1), string(binaryLabelMetrics.metric), binaryLabelMetrics.value, ...
        'VariableNames', {'section','metric','value'}) ...
    ];
writetable(summaryOut, fullfile(out_dir, 'comparison_summary_metrics.csv'));

% ===================== PLOTS =====================
f1 = figure('Color','w','Position',[100 100 900 350]);
plot(J.time_s/60, J.burrow_manual, '-', 'LineWidth', 1.5); hold on;
plot(J.time_s/60, J.burrow_auto, '-', 'LineWidth', 1.2);
xlabel('Time (min)'); ylabel('Burrow depth (mm)');
legend({'Manual reference','Automated'}, 'Location','best');
title('Trajectory overlay: burrow depth'); grid on;
exportgraphics(f1, fullfile(out_dir, 'Fig_compare_01_trajectory_overlay.png'), 'Resolution', 300);

f2 = figure('Color','w','Position',[100 100 900 350]);
plot(J.time_s/60, J.burrow_auto - J.burrow_manual, '-', 'LineWidth', 1.2); hold on; yline(0,'--');
xlabel('Time (min)'); ylabel('Auto - Manual (mm)');
title('Trajectory error over time'); grid on;
exportgraphics(f2, fullfile(out_dir, 'Fig_compare_02_trajectory_error.png'), 'Resolution', 300);

f3 = figure('Color','w','Position',[100 100 450 450]);
scatter(J.burrow_manual, J.burrow_auto, 18, 'filled'); hold on;
mn = safe_min([J.burrow_manual; J.burrow_auto]);
mx = safe_max([J.burrow_manual; J.burrow_auto]);
if isfinite(mn) && isfinite(mx)
    plot([mn mx], [mn mx], '--', 'LineWidth', 1);
end
axis equal; grid on;
xlabel('Manual burrow depth (mm)'); ylabel('Automated burrow depth (mm)');
title('Manual vs automated burrow depth');
exportgraphics(f3, fullfile(out_dir, 'Fig_compare_03_scatter_manual_vs_auto.png'), 'Resolution', 300);

x1 = J.burrow_manual(validBurrow); x2 = J.burrow_auto(validBurrow);
meanBA = (x1 + x2) / 2; diffBA = x2 - x1;
f4 = figure('Color','w','Position',[100 100 520 420]);
scatter(meanBA, diffBA, 18, 'filled'); hold on;
if isfinite(ba_bias),  yline(ba_bias,  '-', 'LineWidth', 1.2); end
if isfinite(ba_upper), yline(ba_upper, '--', 'LineWidth', 1.0); end
if isfinite(ba_lower), yline(ba_lower, '--', 'LineWidth', 1.0); end
xlabel('Mean of manual and automated burrow depth (mm)'); ylabel('Auto - Manual (mm)');
title('Bland-Altman plot: burrow depth'); grid on;
exportgraphics(f4, fullfile(out_dir, 'Fig_compare_04_bland_altman_burrow_depth.png'), 'Resolution', 300);

f5 = figure('Color','w','Position',[100 100 1000 420]);
tiledlayout(2,1,'TileSpacing','compact','Padding','compact');
nexttile; hold on; grid on; plot_event_spans(Bm, "BURROW", 1.0); plot_event_spans(Bm, "RESURF", 0.0);
ylim([-0.5 1.5]); yticks([0 1]); yticklabels({'Resurf','Burrow'}); title('Manual reference events'); xlabel('Time (min)');
nexttile; hold on; grid on; plot_event_spans(Ba, "BURROW", 1.0); plot_event_spans(Ba, "RESURF", 0.0);
ylim([-0.5 1.5]); yticks([0 1]); yticklabels({'Resurf','Burrow'}); title('Automated events'); xlabel('Time (min)');
exportgraphics(f5, fullfile(out_dir, 'Fig_compare_05_event_timeline.png'), 'Resolution', 300);

commonNumeric = intersect(Rm.Properties.VariableNames, Ra.Properties.VariableNames);
keepNum = false(size(commonNumeric));
for i = 1:numel(commonNumeric)
    keepNum(i) = isnumeric(Rm.(commonNumeric{i})) && isnumeric(Ra.(commonNumeric{i}));
end
commonNumeric = commonNumeric(keepNum);
selectedTrialMetrics = intersect(commonNumeric, { ...
    'net_depth_change_mm', 'peak_rate_mmph', 'p95_rate_mmph', ...
    'pos_disp_mm', 'neg_disp_mm', 'path_length_mm', 'wiggle_ratio', ...
    'effort_burrow_mm', 'effort_resurf_mm', ...
    'n_burrowing_bouts', 'n_resurfacing_bouts', ...
    'n_committed_burrowing_events', 'n_committed_resurfacing_events'});
if ~isempty(selectedTrialMetrics)
    f6 = figure('Color','w','Position',[100 100 1100 420]);
    valsM = zeros(numel(selectedTrialMetrics),1); valsA = zeros(numel(selectedTrialMetrics),1);
    for i = 1:numel(selectedTrialMetrics)
        if height(Rm) >= 1, valsM(i) = Rm.(selectedTrialMetrics{i})(1); else, valsM(i) = NaN; end
        if height(Ra) >= 1, valsA(i) = Ra.(selectedTrialMetrics{i})(1); else, valsA(i) = NaN; end
    end
    bar([valsM valsA]); grid on;
    xticks(1:numel(selectedTrialMetrics)); xticklabels(strrep(selectedTrialMetrics, '_', '\_')); xtickangle(45);
    legend({'Manual','Automated'}, 'Location','best'); title('Trial-summary comparison');
    exportgraphics(f6, fullfile(out_dir, 'Fig_compare_06_trial_metrics_bar.png'), 'Resolution', 300);
end

fprintf('\nSaved Part B outputs to:\n  %s\n', out_dir);

% ===================== LOCAL FUNCTIONS =====================

end

function r = safe_corr(x, y)
x = x(:); y = y(:); ok = isfinite(x) & isfinite(y);
if sum(ok) < 2, r = NaN; else, C = corrcoef(x(ok), y(ok)); r = C(1,2); end
end

function ccc = lin_ccc(x, y)
x = x(:); y = y(:); ok = isfinite(x) & isfinite(y); x = x(ok); y = y(ok);
if numel(x) < 2, ccc = NaN; return; end
mx = mean(x); my = mean(y); vx = var(x,1); vy = var(y,1); covxy = mean((x-mx).*(y-my));
ccc = (2*covxy) / (vx + vy + (mx-my)^2);
end

function [biasBA, sdBA, upperBA, lowerBA] = bland_altman_stats(x, y)
d = y - x;
if isempty(d) || all(~isfinite(d))
    biasBA = NaN; sdBA = NaN; upperBA = NaN; lowerBA = NaN;
    return;
end
biasBA = mean(d, 'omitnan');
sdBA = std(d, 'omitnan');
upperBA = biasBA + 1.96*sdBA;
lowerBA = biasBA - 1.96*sdBA;
end

function v = safe_mean(x)
x = x(isfinite(x));
if isempty(x), v = NaN; else, v = mean(x); end
end

function v = safe_rmse(x)
x = x(isfinite(x));
if isempty(x), v = NaN; else, v = sqrt(mean(x.^2)); end
end

function v = safe_max(x)
x = x(isfinite(x));
if isempty(x), v = NaN; else, v = max(x); end
end

function v = safe_min(x)
x = x(isfinite(x));
if isempty(x), v = NaN; else, v = min(x); end
end

function [summaryTbl, matchTbl] = compare_event_tables(Bm, Ba)
types = unique(string([Bm.bout_type; Ba.bout_type]));
matchTbl = empty_match_table();
summary_metric = strings(0,1); summary_value = zeros(0,1);
for tt = 1:numel(types)
    typ = types(tt);
    M = Bm(Bm.bout_type == typ, :); A = Ba(Ba.bout_type == typ, :);
    [pairs, ~, ~] = greedy_match_events(M, A);
    nM = height(M); nA = height(A); nMatch = height(pairs);
    prec = nMatch / max(nA, 1); rec = nMatch / max(nM, 1); f1 = 2 * prec * rec / max(prec + rec, eps);
    if nMatch > 0
        onsetErr = pairs.auto_start - pairs.manual_start;
        endErr   = pairs.auto_end   - pairs.manual_end;
        durErr   = pairs.auto_dur   - pairs.manual_dur;
        iouVals  = pairs.iou;
    else
        onsetErr = NaN; endErr = NaN; durErr = NaN; iouVals = NaN;
    end
    occurrenceAgreement = nMatch / max(max(nM, nA), 1);
    pairs.bout_type = repmat(string(typ), height(pairs), 1);
    pairs = pairs(:, matchTbl.Properties.VariableNames);
    matchTbl = [matchTbl; pairs]; %#ok<AGROW>
    add_metric([char(typ) '_n_manual'], nM);
    add_metric([char(typ) '_n_auto'], nA);
    add_metric([char(typ) '_n_matched'], nMatch);
    add_metric([char(typ) '_precision'], prec);
    add_metric([char(typ) '_recall'], rec);
    add_metric([char(typ) '_f1'], f1);
    add_metric([char(typ) '_occurrence_overlap_agreement'], occurrenceAgreement);
    add_metric([char(typ) '_median_tiou'], median(iouVals, 'omitnan'));
    add_metric([char(typ) '_mean_tiou'], mean(iouVals, 'omitnan'));
    add_metric([char(typ) '_median_onset_error_min'], median(onsetErr, 'omitnan'));
    add_metric([char(typ) '_mae_onset_error_min'], mean(abs(onsetErr), 'omitnan'));
    add_metric([char(typ) '_median_duration_error_min'], median(durErr, 'omitnan'));
    add_metric([char(typ) '_mae_duration_error_min'], mean(abs(durErr), 'omitnan'));
    add_metric([char(typ) '_median_end_error_min'], median(endErr, 'omitnan'));
    add_metric([char(typ) '_mae_end_error_min'], mean(abs(endErr), 'omitnan'));
end
summaryTbl = table(summary_metric, summary_value, 'VariableNames', {'metric','value'});
    function add_metric(name, val)
        summary_metric(end+1,1) = string(name); %#ok<AGROW>
        summary_value(end+1,1) = val; %#ok<AGROW>
    end
end

function [pairs, unmatchedM, unmatchedA] = greedy_match_events(M, A)
pairs = empty_pair_table();
unmatchedM = (1:height(M))';
unmatchedA = (1:height(A))';
if isempty(M) || isempty(A), return; end
IoU = zeros(height(M), height(A));
for i = 1:height(M)
    for j = 1:height(A)
        IoU(i,j) = event_iou(M.start_time_min(i), M.end_time_min(i), A.start_time_min(j), A.end_time_min(j));
    end
end
usedM = false(height(M),1); usedA = false(height(A),1);
while true
    IoU_masked = IoU; IoU_masked(usedM,:) = -1; IoU_masked(:,usedA) = -1;
    [bestVal, idx] = max(IoU_masked(:));
    if bestVal <= 0, break; end
    [i, j] = ind2sub(size(IoU_masked), idx);
    usedM(i) = true; usedA(j) = true;
    row = table(i, j, M.start_time_min(i), M.end_time_min(i), M.duration_min(i), A.start_time_min(j), A.end_time_min(j), A.duration_min(j), bestVal, ...
        'VariableNames', pairs.Properties.VariableNames);
    pairs = [pairs; row]; %#ok<AGROW>
end
unmatchedM = find(~usedM); unmatchedA = find(~usedA);
end

function x = event_iou(s1, e1, s2, e2)
inter = max(0, min(e1,e2) - max(s1,s2)); union = max(e1,e2) - min(s1,s2);
if union <= 0, x = 0; else, x = inter / union; end
end

function T = empty_pair_table()
T = table( ...
    zeros(0,1), zeros(0,1), ...
    zeros(0,1), zeros(0,1), zeros(0,1), ...
    zeros(0,1), zeros(0,1), zeros(0,1), ...
    zeros(0,1), ...
    'VariableNames', { ...
    'manual_id','auto_id', ...
    'manual_start','manual_end','manual_dur', ...
    'auto_start','auto_end','auto_dur', ...
    'iou'});
end

function T = empty_match_table()
T = empty_pair_table();
T.bout_type = strings(0,1);
end


function Tcmp = compare_trial_tables(Rm, Ra)
varsM = Rm.Properties.VariableNames; varsA = Ra.Properties.VariableNames; common = intersect(varsM, varsA);
keep = {};
for i = 1:numel(common)
    v = common{i};
    if isnumeric(Rm.(v)) && isnumeric(Ra.(v)), keep{end+1} = v; end %#ok<AGROW>
end
metric = strings(0,1); manual = zeros(0,1); auto = zeros(0,1); diffv = zeros(0,1); reldiff = zeros(0,1);
for i = 1:numel(keep)
    v = keep{i};
    if height(Rm) >= 1, m = Rm.(v)(1); else, m = NaN; end
    if height(Ra) >= 1, a = Ra.(v)(1); else, a = NaN; end
    metric(end+1,1) = string(v); manual(end+1,1) = m; auto(end+1,1) = a; diffv(end+1,1) = a - m;
    if isfinite(m) && abs(m) > eps, reldiff(end+1,1) = (a - m) / m; else, reldiff(end+1,1) = NaN; end
end
Tcmp = table(metric, manual, auto, diffv, reldiff, 'VariableNames', {'metric','manual','auto','auto_minus_manual','relative_difference'});
end

function Tbin = compare_trial_binary_labels(Rm, Ra)
candidateLabels = {'trial_accept_event_inference','n_burrowing_bouts','n_resurfacing_bouts','n_committed_burrowing_events','n_committed_resurfacing_events'};
metric = strings(0,1); value = zeros(0,1);
for i = 1:numel(candidateLabels)
    v = candidateLabels{i};
    if ismember(v, Rm.Properties.VariableNames) && ismember(v, Ra.Properties.VariableNames)
        if height(Rm) >= 1, m = Rm.(v)(1); else, m = NaN; end
        if height(Ra) >= 1, a = Ra.(v)(1); else, a = NaN; end
        if contains(v, 'n_')
            m_bin = double(m > 0); a_bin = double(a > 0); labelName = [v '_binary'];
        else
            m_bin = double(logical(m)); a_bin = double(logical(a)); labelName = v;
        end
        agree = double(m_bin == a_bin); kap = cohens_kappa_binary(m_bin, a_bin);
        metric(end+1,1) = string([labelName '_agreement']); value(end+1,1) = agree;
        metric(end+1,1) = string([labelName '_cohens_kappa']); value(end+1,1) = kap;
    end
end
Tbin = table(metric, value, 'VariableNames', {'metric','value'});
end

function k = cohens_kappa_binary(x, y)
x = double(x(:)); y = double(y(:));
if numel(x) ~= numel(y) || isempty(x), k = NaN; return; end
p0 = mean(x == y);
px1 = mean(x == 1); px0 = mean(x == 0); py1 = mean(y == 1); py0 = mean(y == 0);
pe = px1 * py1 + px0 * py0;
if abs(1 - pe) < eps, k = NaN; else, k = (p0 - pe) / (1 - pe); end
end

function plot_event_spans(B, typ, y)
S = B(string(B.bout_type) == string(typ), :);
for i = 1:height(S)
    patch([S.start_time_min(i) S.end_time_min(i) S.end_time_min(i) S.start_time_min(i)], [y-0.3 y-0.3 y+0.3 y+0.3], [0.5 0.5 0.5], 'FaceAlpha', 0.35, 'EdgeColor', 'none');
end
end
