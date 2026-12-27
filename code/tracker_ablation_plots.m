function tracker_ablation_plots()
paths=study_paths(2);

base_dir = paths.abl;

manual_csv = fullfile(paths.base,'manual_detector_input_dataset2.csv');
full_csv    = fullfile(base_dir, 'auto_tracker_results.csv');
templ_csv   = fullfile(base_dir, 'template_only_results.csv');
noedge_csv  = fullfile(base_dir, 'no_edge_refinement_results.csv');

out_dir = fullfile(paths.out, 'tracker_ablation_plots');
if ~exist(out_dir,'dir'), mkdir(out_dir); end

mm_per_px = 1/35.19;  %#ok<NASGU>
M = readtable(manual_csv);
F = readtable(full_csv);
T = readtable(templ_csv);
E = readtable(noedge_csv);

Jf = join_tracker_to_manual(M, F, 'full');
Jt = join_tracker_to_manual(M, T, 'template_only');
Je = join_tracker_to_manual(M, E, 'no_edge_refinement');
metrics = [ ...
    variant_metrics(Jf, 'Full framework');
    variant_metrics(Jt, 'Template only');
    variant_metrics(Je, 'No edge refinement')];

writetable(metrics, fullfile(out_dir, 'tracker_ablation_summary_metrics.csv'));
fig1 = figure('Color','w','Position',[100 100 1000 420]);
hold on; grid on;
plot(M.time_s/60, M.burrow_smooth_mm, 'k-', 'LineWidth', 1.8);
plot(Jf.time_min, Jf.burrow_auto, '-', 'LineWidth', 1.4);
plot(Jt.time_min, Jt.burrow_auto, '-', 'LineWidth', 1.4);
plot(Je.time_min, Je.burrow_auto, '-', 'LineWidth', 1.4);
xlabel('Time (min)'); ylabel('Burrow depth (mm)');
title('Tracker ablation: burrow-depth trajectories');
legend({'Manual reference','Full framework','Template only','No edge refinement'}, 'Location','best');
exportgraphics(fig1, fullfile(out_dir, 'Fig_Tracker_01_trajectory_overlay.png'), 'Resolution', 300);
fig2 = figure('Color','w','Position',[100 100 1000 420]);
hold on; grid on;
yline(0,'--k');
plot(Jf.time_min, Jf.burrow_auto - Jf.burrow_manual, '-', 'LineWidth', 1.4);
plot(Jt.time_min, Jt.burrow_auto - Jt.burrow_manual, '-', 'LineWidth', 1.4);
plot(Je.time_min, Je.burrow_auto - Je.burrow_manual, '-', 'LineWidth', 1.4);
xlabel('Time (min)'); ylabel('Auto - manual burrow depth (mm)');
title('Tracker ablation: trajectory error over time');
legend({'Zero error','Full framework','Template only','No edge refinement'}, 'Location','best');
exportgraphics(fig2, fullfile(out_dir, 'Fig_Tracker_02_trajectory_error_over_time.png'), 'Resolution', 300);
fig3 = figure('Color','w','Position',[100 100 1100 420]);
tiledlayout(1,4,'TileSpacing','compact','Padding','compact');

labels = metrics.variant;

nexttile; bar(metrics.frame_rmse_px); grid on;
xticks(1:numel(labels)); xticklabels(labels); xtickangle(30);
ylabel('Frame RMSE (px)'); title('Frame RMSE');

nexttile; bar(metrics.frac_within_15px*100); grid on;
xticks(1:numel(labels)); xticklabels(labels); xtickangle(30);
ylabel('Within 15 px (%)'); title('Tolerance agreement');

nexttile; bar(metrics.traj_rmse_mm); grid on;
xticks(1:numel(labels)); xticklabels(labels); xtickangle(30);
ylabel('Trajectory RMSE (mm)'); title('Trajectory RMSE');

nexttile; bar(metrics.lin_ccc); grid on;
xticks(1:numel(labels)); xticklabels(labels); xtickangle(30);
ylabel('Lin''s CCC'); title('Trajectory concordance');

exportgraphics(fig3, fullfile(out_dir, 'Fig_Tracker_03_summary_metrics.png'), 'Resolution', 300);
fig4 = figure('Color','w','Position',[100 100 1200 360]);
tiledlayout(1,3,'TileSpacing','compact','Padding','compact');
plot_ba(Jf, 'Full framework');
plot_ba(Jt, 'Template only');
plot_ba(Je, 'No edge refinement');
exportgraphics(fig4, fullfile(out_dir, 'Fig_Tracker_04_bland_altman.png'), 'Resolution', 300);
fig5 = figure('Color','w','Position',[100 100 950 380]);
hold on; grid on;
histogram(Jf.dy_px, 'Normalization','probability', 'DisplayStyle','stairs', 'LineWidth',1.6);
histogram(Jt.dy_px, 'Normalization','probability', 'DisplayStyle','stairs', 'LineWidth',1.6);
histogram(Je.dy_px, 'Normalization','probability', 'DisplayStyle','stairs', 'LineWidth',1.6);
xlabel('Signed y error: auto - manual (px)'); ylabel('Probability');
title('Tracker ablation: distribution of signed vertical error');
legend({'Full framework','Template only','No edge refinement'}, 'Location','best');
exportgraphics(fig5, fullfile(out_dir, 'Fig_Tracker_05_signed_y_error_distribution.png'), 'Resolution', 300);

fprintf('Saved tracker ablation plots to:\n%s\n', out_dir);
end

function J = join_tracker_to_manual(M, A, name)
    % standardize manual
    Msub = table();
    Msub.frame = pickcol(M, {'frame','frame_idx'});
    Msub.time_s = pickcol(M, {'time_s'});
    Msub.burrow_manual = pickcol(M, {'burrow_smooth_mm','burrow_mm','burrow_depth_mm'});
    Msub.y_manual = pickcol(M, {'y_top_px','top_y_px'});

    Asub = table();
    Asub.frame = pickcol(A, {'frame','frame_idx'});
    Asub.time_s = pickcol(A, {'time_s'});
    Asub.burrow_auto = pickcol(A, {'burrow_smooth_mm','burrow_mm'});
    Asub.y_auto = pickcol(A, {'top_y_px','y_top_px'});
    Asub.mask_auto = pickcol(A, {'mask_detected'});

    J = innerjoin(Msub, Asub, 'Keys', {'frame','time_s'});
    J.time_min = J.time_s / 60;
    J.dy_px = J.y_auto - J.y_manual;
    J.variant = repmat(string(name), height(J), 1);
end

function T = variant_metrics(J, name)
    valid = isfinite(J.burrow_manual) & isfinite(J.burrow_auto) & isfinite(J.dy_px);
    errD = J.burrow_auto(valid) - J.burrow_manual(valid);

    T = table();
    T.variant = string(name);
    T.n_joined = sum(valid);
    T.frame_rmse_px = sqrt(mean(J.dy_px(valid).^2, 'omitnan'));
    T.frame_mae_px = mean(abs(J.dy_px(valid)), 'omitnan');
    T.frac_within_15px = mean(abs(J.dy_px(valid)) <= 15, 'omitnan');
    T.traj_rmse_mm = sqrt(mean(errD.^2, 'omitnan'));
    T.traj_mae_mm = mean(abs(errD), 'omitnan');
    T.traj_bias_mm = mean(errD, 'omitnan');
    T.pearson_r = safe_corr(J.burrow_manual(valid), J.burrow_auto(valid));
    T.lin_ccc = lin_ccc(J.burrow_manual(valid), J.burrow_auto(valid));
    if ismember('mask_auto', J.Properties.VariableNames)
        T.det_fraction = mean(logical(J.mask_auto), 'omitnan');
    else
        T.det_fraction = NaN;
    end
end

function plot_ba(J, ttl)
    nexttile; hold on; grid on;
    valid = isfinite(J.burrow_manual) & isfinite(J.burrow_auto);
    x1 = J.burrow_manual(valid);
    x2 = J.burrow_auto(valid);
    m = (x1+x2)/2;
    d = x2-x1;
    bias = mean(d,'omitnan'); sd = std(d,'omitnan');
    scatter(m, d, 10, 'filled');
    yline(bias, '-', 'LineWidth', 1.2);
    yline(bias+1.96*sd, '--', 'LineWidth', 1);
    yline(bias-1.96*sd, '--', 'LineWidth', 1);
    xlabel('Mean depth (mm)'); ylabel('Auto - manual (mm)');
    title(ttl);
end

function v = pickcol(T, candidates)
    v = [];
    for i = 1:numel(candidates)
        if ismember(candidates{i}, T.Properties.VariableNames)
            v = T.(candidates{i});
            return;
        end
    end
    error('Could not find any of these columns: %s', strjoin(candidates, ', '));
end

function r = safe_corr(x, y)
    ok = isfinite(x) & isfinite(y);
    if sum(ok) < 2
        r = NaN;
    else
        C = corrcoef(x(ok), y(ok));
        r = C(1,2);
    end
end

function ccc = lin_ccc(x, y)
    ok = isfinite(x) & isfinite(y);
    x = x(ok); y = y(ok);
    if numel(x) < 2
        ccc = NaN; return;
    end
    mx = mean(x); my = mean(y);
    vx = var(x,1); vy = var(y,1);
    covxy = mean((x-mx).*(y-my));
    ccc = (2*covxy)/(vx+vy+(mx-my)^2);
end
