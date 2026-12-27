function detector_ablation_plots()
paths=study_paths(2);

base_dir = paths.abl;

full_bouts_csv   = fullfile(base_dir, 'auto_run_behavior_bouts_all_minutes.csv');
full_trial_csv   = fullfile(base_dir, 'auto_run_behavior_trial_summary_minutes.csv');

simple_bouts_csv = fullfile(base_dir, 'simple_detector_behavior_bouts_all_minutes.csv');
simple_trial_csv = fullfile(base_dir, 'simple_detector_behavior_trial_summary_minutes.csv');

nomulti_bouts_csv = fullfile(base_dir, 'no_multiscale_behavior_bouts_all_minutes.csv');
nomulti_trial_csv = fullfile(base_dir, 'no_multiscale_behavior_trial_summary_minutes.csv');

out_dir = fullfile(paths.out, 'detector_ablation_plots');
if ~exist(out_dir,'dir'), mkdir(out_dir); end
Bf = readtable(full_bouts_csv);
Tf = readtable(full_trial_csv);
Bs = readtable(simple_bouts_csv);
Ts = readtable(simple_trial_csv);
Bn = readtable(nomulti_bouts_csv);
Tn = readtable(nomulti_trial_csv);

% Standardize bout_type if needed
for X = {'Bf','Bs','Bn'}
    tmp = eval(X{1});
    if ismember('bout_type', tmp.Properties.VariableNames)
        tmp.bout_type = string(tmp.bout_type);
    end
    eval([X{1} ' = tmp;']);
end
summary = table();
summary = [summary; summarize_detector('Full framework', Bf, Tf)];
summary = [summary; summarize_detector('Simple detector', Bs, Ts)];
summary = [summary; summarize_detector('No multiscale', Bn, Tn)];

writetable(summary, fullfile(out_dir, 'detector_ablation_summary_metrics.csv'));
match_simple  = summarize_vs_full(Bf, Bs, 'Simple detector');
match_nomulti = summarize_vs_full(Bf, Bn, 'No multiscale');
match_tbl = [match_simple; match_nomulti];
writetable(match_tbl, fullfile(out_dir, 'detector_ablation_vs_full_metrics.csv'));
fig1 = figure('Color','w','Position',[100 100 1000 520]);
tiledlayout(3,1,'TileSpacing','compact','Padding','compact');
plot_timeline(Bf, 'Full framework');
plot_timeline(Bs, 'Simple detector');
plot_timeline(Bn, 'No multiscale');
exportgraphics(fig1, fullfile(out_dir, 'Fig_Detector_01_event_timelines.png'), 'Resolution', 300);
fig2 = figure('Color','w','Position',[100 100 1100 400]);
tiledlayout(1,4,'TileSpacing','compact','Padding','compact');
labels = summary.variant;

nexttile; bar(summary.n_burrowing_bouts); grid on;
xticks(1:numel(labels)); xticklabels(labels); xtickangle(30);
ylabel('Count'); title('Burrowing bouts');

nexttile; bar(summary.n_committed_burrowing_events); grid on;
xticks(1:numel(labels)); xticklabels(labels); xtickangle(30);
ylabel('Count'); title('Committed burrow events');

nexttile; bar(summary.net_depth_change_mm); grid on;
xticks(1:numel(labels)); xticklabels(labels); xtickangle(30);
ylabel('mm'); title('Net depth change');

nexttile; bar(summary.latency_first_committed_burrow_min); grid on;
xticks(1:numel(labels)); xticklabels(labels); xtickangle(30);
ylabel('min'); title('Latency to first committed burrow');

exportgraphics(fig2, fullfile(out_dir, 'Fig_Detector_02_summary_metrics.png'), 'Resolution', 300);
fig3 = figure('Color','w','Position',[100 100 900 360]);
tiledlayout(1,2,'TileSpacing','compact','Padding','compact');

nexttile; hold on; grid on;
starts = [first_burrow_start(Bf), first_burrow_start(Bs), first_burrow_start(Bn)];
bar(starts);
xticks(1:3); xticklabels({'Full','Simple','No multiscale'});
ylabel('Start time (min)'); title('First burrowing bout start');

nexttile; hold on; grid on;
durs = [first_burrow_duration(Bf), first_burrow_duration(Bs), first_burrow_duration(Bn)];
bar(durs);
xticks(1:3); xticklabels({'Full','Simple','No multiscale'});
ylabel('Duration (min)'); title('First burrowing bout duration');

exportgraphics(fig3, fullfile(out_dir, 'Fig_Detector_03_start_duration_comparison.png'), 'Resolution', 300);
fig4 = figure('Color','w','Position',[100 100 950 260]);
hold on; grid on;
plot_event_bars(Bf, 3, 'Full');
plot_event_bars(Bs, 2, 'Simple');
plot_event_bars(Bn, 1, 'No multiscale');
yticks([1 2 3]); yticklabels({'No multiscale','Simple','Full'});
xlabel('Time (min)'); title('Burrowing intervals across detector variants');
exportgraphics(fig4, fullfile(out_dir, 'Fig_Detector_04_burrowing_windows_overlay.png'), 'Resolution', 300);

fprintf('Saved detector ablation plots to:\n%s\n', out_dir);
end

function T = summarize_detector(name, B, trial)
    T = table();
    T.variant = string(name);
    T.n_burrowing_bouts = count_type(B, 'BURROW');
    T.n_resurfacing_bouts = count_type(B, 'RESURF');
    T.n_committed_burrowing_events = getv(trial, 'n_committed_burrowing_events');
    T.n_committed_resurfacing_events = getv(trial, 'n_committed_resurfacing_events');
    T.net_depth_change_mm = getv(trial, 'net_depth_change_mm');
    T.peak_rate_mmph = getv(trial, 'peak_rate_mmph');
    T.path_length_mm = getv(trial, 'path_length_mm');
    T.wiggle_ratio = getv(trial, 'wiggle_ratio');
    T.latency_first_committed_burrow_min = getv(trial, 'latency_first_committed_burrow_min');
end

function T = summarize_vs_full(Bref, Btest, name)
    T = table();
    T.variant = string(name);
    bf = first_burrow(Bref);
    bt = first_burrow(Btest);
    if isempty(bf) || isempty(bt)
        T.tiou_vs_full = NaN;
        T.onset_error_min = NaN;
        T.duration_error_min = NaN;
    else
        T.tiou_vs_full = event_iou(bf.start_time_min, bf.end_time_min, bt.start_time_min, bt.end_time_min);
        T.onset_error_min = bt.start_time_min - bf.start_time_min;
        T.duration_error_min = bt.duration_min - bf.duration_min;
    end
end

function plot_timeline(B, ttl)
    nexttile; hold on; grid on;
    plot_event_bars(B(B.bout_type=="BURROW",:), 1, 'Burrow');
    plot_event_bars(B(B.bout_type=="RESURF",:), 0, 'Resurf');
    ylim([-0.5 1.5]);
    yticks([0 1]); yticklabels({'Resurf','Burrow'});
    xlabel('Time (min)'); title(ttl);
end

function plot_event_bars(B, y, ~)
    for i = 1:height(B)
        s = B.start_time_min(i); e = B.end_time_min(i);
        patch([s e e s], [y-0.3 y-0.3 y+0.3 y+0.3], [0.5 0.5 0.5], ...
            'FaceAlpha', 0.35, 'EdgeColor', 'none');
    end
end

function n = count_type(B, typ)
    if isempty(B), n = 0; return; end
    n = sum(B.bout_type == string(typ));
end

function v = getv(T, var)
    if ismember(var, T.Properties.VariableNames)
        v = T.(var)(1);
    else
        v = NaN;
    end
end

function b = first_burrow(B)
    S = B(B.bout_type=="BURROW", :);
    if isempty(S)
        b = [];
    else
        S = sortrows(S, 'start_time_min');
        b = S(1,:);
    end
end

function s = first_burrow_start(B)
    b = first_burrow(B);
    if isempty(b), s = NaN; else, s = b.start_time_min; end
end

function d = first_burrow_duration(B)
    b = first_burrow(B);
    if isempty(b), d = NaN; else, d = b.duration_min; end
end

function x = event_iou(s1, e1, s2, e2)
    inter = max(0, min(e1,e2) - max(s1,s2));
    union = max(e1,e2) - min(s1,s2);
    if union <= 0
        x = 0;
    else
        x = inter / union;
    end
end
