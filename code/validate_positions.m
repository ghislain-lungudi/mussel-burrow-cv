function validate_positions(d)
if nargin<1, d=2; end
paths=study_paths(d);
%% frame_level_localization_validation_and_manual_detector_export.m
% Part A: - Frame-level localization comparison against agreed manual consensus
%         - Localization metrics and plots
%         - Export of manual detector-input CSV matching detector requirements
%
%% ===================== USER SETTINGS =====================
base_dir = paths.base;

auto_csv = paths.auto;
manual_csv = paths.consensus;
bedline_mat = fullfile(base_dir, 'bed_line.mat');               % <-- change if needed

out_dir = fullfile(paths.out,'Frame_validation');
if ~exist(out_dir, 'dir'), mkdir(out_dir); end

mm_per_px = paths.scale;
mussel_length_mm = 81.33;
mussel_length_px = mussel_length_mm / mm_per_px;

tol_px = [5 10 15 20 35];

%% ===================== LOAD INPUT TABLES =====================
A = readtable(auto_csv);
M = readtable(manual_csv);

assert(ismember('frame_idx', M.Properties.VariableNames), 'Manual CSV missing frame_idx');
assert(ismember('time_s',    M.Properties.VariableNames), 'Manual CSV missing time_s');
assert(ismember('x_top_px',  M.Properties.VariableNames), 'Manual CSV missing x_top_px');
assert(ismember('y_top_px',  M.Properties.VariableNames), 'Manual CSV missing y_top_px');

% ── Candidate lists (add more synonyms here if needed) ───────────────────
% frame
frame_candidates = {'frame_idx','frame','frame_num','frame_number','Frame','FrameIdx','FrameIndex'};
% time
time_candidates  = {'time_s','time','time_sec','timestamp_s','t_s','ts','Time_s','Time'};
% x apex
x_candidates     = {'x_top_px','apex_x_px','top_x_px','x_px','x_apex_px', ...
                     'apex_x','top_x','centroid_x_px','cx_px','X_px', ...
                     'x_coord_px','x_coord','xCoord','X','x_tip_px', ...
                     'mussel_x_px','tip_x_px','head_x_px'};
% y apex
y_candidates     = {'y_top_px','apex_y_px','top_y_px','top_y','y_px','y_apex_px', ...
                     'apex_y','top_y','centroid_y_px','cy_px','Y_px', ...
                     'y_coord_px','y_coord','yCoord','Y','y_tip_px', ...
                     'mussel_y_px','tip_y_px','head_y_px'};

auto_frame_var = pick_first_existing(A.Properties.VariableNames, frame_candidates);
auto_time_var  = pick_first_existing(A.Properties.VariableNames, time_candidates);
auto_x_var     = pick_first_existing(A.Properties.VariableNames, x_candidates);
auto_y_var     = pick_first_existing(A.Properties.VariableNames, y_candidates);

% ── Informative errors that print actual column names ────────────────────
check_column_found(auto_frame_var, 'frame',  A.Properties.VariableNames, frame_candidates, auto_csv);
check_column_found(auto_time_var,  'time',   A.Properties.VariableNames, time_candidates,  auto_csv);
check_column_found(auto_x_var,     'x apex', A.Properties.VariableNames, x_candidates,     auto_csv);
check_column_found(auto_y_var,     'y apex', A.Properties.VariableNames, y_candidates,     auto_csv);

fprintf('Auto CSV column mapping:\n');
fprintf('  frame  : %s\n', auto_frame_var);
fprintf('  time   : %s\n', auto_time_var);
fprintf('  x apex : %s\n', auto_x_var);
fprintf('  y apex : %s\n', auto_y_var);

A_sub = table();
A_sub.frame_idx = A.(auto_frame_var);
A_sub.time_s    = A.(auto_time_var);
A_sub.x_auto_px = A.(auto_x_var);
A_sub.y_auto_px = A.(auto_y_var);

M_sub = table();
M_sub.frame_idx   = M.frame_idx;
M_sub.time_s      = M.time_s;
M_sub.x_manual_px = M.x_top_px;
M_sub.y_manual_px = M.y_top_px;

has_visibility = ismember('visibility_label', M.Properties.VariableNames);
if has_visibility
    M_sub.visibility_label = string(M.visibility_label);
end

%% ===================== JOIN TABLES =====================
J = innerjoin(M_sub, A_sub, 'Keys', {'frame_idx','time_s'});

J.valid_manual = isfinite(J.x_manual_px) & isfinite(J.y_manual_px);
J.valid_auto   = isfinite(J.x_auto_px)   & isfinite(J.y_auto_px);
J.valid_both   = J.valid_manual & J.valid_auto;

J.dx_px = J.x_auto_px - J.x_manual_px;
J.dy_px = J.y_auto_px - J.y_manual_px;
J.euclid_px = sqrt(J.dx_px.^2 + J.dy_px.^2);

J.dx_mm = J.dx_px * mm_per_px;
J.dy_mm = J.dy_px * mm_per_px;
J.euclid_mm = J.euclid_px * mm_per_px;

valid = J.valid_both;

%% ===================== METRICS =====================
metrics = strings(0,1);
values  = zeros(0,1);

metrics(end+1,1) = "n_frames_joined"; values(end+1,1) = height(J);
metrics(end+1,1) = "n_valid_manual";  values(end+1,1) = sum(J.valid_manual);
metrics(end+1,1) = "n_valid_auto";    values(end+1,1) = sum(J.valid_auto);
metrics(end+1,1) = "n_valid_both";    values(end+1,1) = sum(valid);

if any(valid)
    epx = J.euclid_px(valid);
    emm = J.euclid_mm(valid);

    metrics(end+1,1) = "mean_euclid_px";   values(end+1,1) = mean(epx,'omitnan');
    metrics(end+1,1) = "median_euclid_px"; values(end+1,1) = median(epx,'omitnan');
    metrics(end+1,1) = "rmse_euclid_px";   values(end+1,1) = sqrt(mean(epx.^2,'omitnan'));
    metrics(end+1,1) = "p95_euclid_px";    values(end+1,1) = prctile(epx,95);

    metrics(end+1,1) = "mean_euclid_mm";   values(end+1,1) = mean(emm,'omitnan');
    metrics(end+1,1) = "median_euclid_mm"; values(end+1,1) = median(emm,'omitnan');
    metrics(end+1,1) = "rmse_euclid_mm";   values(end+1,1) = sqrt(mean(emm.^2,'omitnan'));
    metrics(end+1,1) = "p95_euclid_mm";    values(end+1,1) = prctile(emm,95);

    metrics(end+1,1) = "mean_dx_px";       values(end+1,1) = mean(J.dx_px(valid),'omitnan');
    metrics(end+1,1) = "mean_dy_px";       values(end+1,1) = mean(J.dy_px(valid),'omitnan');
    metrics(end+1,1) = "mean_abs_dx_px";   values(end+1,1) = mean(abs(J.dx_px(valid)),'omitnan');
    metrics(end+1,1) = "mean_abs_dy_px";   values(end+1,1) = mean(abs(J.dy_px(valid)),'omitnan');

    metrics(end+1,1) = "mean_dx_mm";       values(end+1,1) = mean(J.dx_mm(valid),'omitnan');
    metrics(end+1,1) = "mean_dy_mm";       values(end+1,1) = mean(J.dy_mm(valid),'omitnan');
    metrics(end+1,1) = "mean_abs_dx_mm";   values(end+1,1) = mean(abs(J.dx_mm(valid)),'omitnan');
    metrics(end+1,1) = "mean_abs_dy_mm";   values(end+1,1) = mean(abs(J.dy_mm(valid)),'omitnan');

    metrics(end+1,1) = "pearson_x";        values(end+1,1) = safe_corr(J.x_manual_px(valid), J.x_auto_px(valid));
    metrics(end+1,1) = "pearson_y";        values(end+1,1) = safe_corr(J.y_manual_px(valid), J.y_auto_px(valid));
    metrics(end+1,1) = "lin_ccc_x";        values(end+1,1) = lin_ccc(J.x_manual_px(valid), J.x_auto_px(valid));
    metrics(end+1,1) = "lin_ccc_y";        values(end+1,1) = lin_ccc(J.y_manual_px(valid), J.y_auto_px(valid));

    for k = 1:numel(tol_px)
        metrics(end+1,1) = string(sprintf('fraction_within_%dpx', tol_px(k)));
        values(end+1,1)  = mean(epx <= tol_px(k));
    end
end

Tmetrics = table(metrics, values, 'VariableNames', {'metric','value'});
writetable(Tmetrics, fullfile(out_dir, 'frame_localization_metrics.csv'));

%% ===================== STRATIFIED BY VISIBILITY =====================
if has_visibility
    visLevels = unique(J.visibility_label);
    visMetric = strings(0,1);
    visGroup  = strings(0,1);
    visValue  = zeros(0,1);

    for i = 1:numel(visLevels)
        g = visLevels(i);
        idx = valid & J.visibility_label == g;
        if ~any(idx), continue; end

        visGroup(end+1,1) = g; visMetric(end+1,1) = "n";                visValue(end+1,1) = sum(idx);
        visGroup(end+1,1) = g; visMetric(end+1,1) = "mean_euclid_px";   visValue(end+1,1) = mean(J.euclid_px(idx),'omitnan');
        visGroup(end+1,1) = g; visMetric(end+1,1) = "median_euclid_px"; visValue(end+1,1) = median(J.euclid_px(idx),'omitnan');
        visGroup(end+1,1) = g; visMetric(end+1,1) = "rmse_euclid_px";   visValue(end+1,1) = sqrt(mean(J.euclid_px(idx).^2,'omitnan'));
        visGroup(end+1,1) = g; visMetric(end+1,1) = "mean_euclid_mm";   visValue(end+1,1) = mean(J.euclid_mm(idx),'omitnan');
        visGroup(end+1,1) = g; visMetric(end+1,1) = "median_euclid_mm"; visValue(end+1,1) = median(J.euclid_mm(idx),'omitnan');

        for k = 1:numel(tol_px)
            visGroup(end+1,1) = g;
            visMetric(end+1,1) = string(sprintf('fraction_within_%dpx', tol_px(k)));
            visValue(end+1,1)  = mean(J.euclid_px(idx) <= tol_px(k));
        end
    end

    Tvis = table(visGroup, visMetric, visValue, ...
        'VariableNames', {'visibility_label','metric','value'});
    writetable(Tvis, fullfile(out_dir, 'frame_localization_by_visibility.csv'));
end

%% ===================== LOAD BEDLINE =====================
bed = load_bedline_struct(bedline_mat);

%% ===================== BUILD MANUAL DETECTOR INPUT CSV =====================
Mdet = table();
Mdet.frame = M.frame_idx;
Mdet.time_s = M.time_s;
Mdet.mask_detected = double(isfinite(M.x_top_px) & isfinite(M.y_top_px));

Mdet.x_top_px = M.x_top_px;
Mdet.y_top_px = M.y_top_px;

nM = height(M);
Mdet.bed_y_at_x_px       = nan(nM,1);
Mdet.height_above_bed_px = nan(nM,1);
Mdet.height_above_bed_mm = nan(nM,1);
Mdet.burrow_depth_px     = nan(nM,1);
Mdet.burrow_depth_mm     = nan(nM,1);

for i = 1:nM
    if Mdet.mask_detected(i) == 1 && bed.enabled
        yb = bed_y_at_x(bed, Mdet.x_top_px(i));
        protrusion_px = yb - Mdet.y_top_px(i);

        Mdet.bed_y_at_x_px(i)       = yb;
        Mdet.height_above_bed_px(i) = protrusion_px;
        Mdet.height_above_bed_mm(i) = protrusion_px * mm_per_px;
        Mdet.burrow_depth_px(i)     = mussel_length_px - protrusion_px;
        Mdet.burrow_depth_mm(i)     = Mdet.burrow_depth_px(i) * mm_per_px;
    end
end

Mdet.burrow_mm        = Mdet.burrow_depth_mm;
Mdet.burrow_smooth_mm = Mdet.burrow_depth_mm;
Mdet.dBurrow_dt_mmps  = nan(nM,1);

if nM >= 1, Mdet.dBurrow_dt_mmps(1) = 0; end
for i = 2:nM
    if isfinite(Mdet.burrow_smooth_mm(i)) && isfinite(Mdet.burrow_smooth_mm(i-1))
        dt_i = Mdet.time_s(i) - Mdet.time_s(i-1);
        if isfinite(dt_i) && dt_i > 0
            Mdet.dBurrow_dt_mmps(i) = (Mdet.burrow_smooth_mm(i) - Mdet.burrow_smooth_mm(i-1)) / dt_i;
        end
    end
end
Mdet.dBurrow_dt_mmps(~isfinite(Mdet.dBurrow_dt_mmps)) = 0;

writetable(Mdet(:, {'time_s','burrow_smooth_mm','dBurrow_dt_mmps','mask_detected'}), ...
    fullfile(out_dir, 'manual_detector_input_minimal.csv'));
writetable(Mdet, fullfile(out_dir, 'manual_detector_input.csv'));


%% ===================== SAVE JOINED TABLE =====================
writetable(J, fullfile(out_dir, 'auto_vs_manual_joined.csv'));

%% ===================== PLOTS =====================
if any(valid)
    f1 = figure('Color','w','Position',[100 100 520 380]);
    histogram(J.euclid_px(valid), 30);
    xlabel('Euclidean localization error (px)'); ylabel('Count');
    title('Frame-level localization error histogram'); grid on;
    exportgraphics(f1, fullfile(out_dir, 'Fig_A1_error_histogram.png'), 'Resolution', 300);

    f2 = figure('Color','w','Position',[100 100 420 420]);
    scatter(J.dx_px(valid), J.dy_px(valid), 18, 'filled'); hold on;
    xline(0,'--'); yline(0,'--'); axis equal; grid on;
    xlabel('x error: auto - manual (px)'); ylabel('y error: auto - manual (px)');
    title('Frame-level signed localization error');
    exportgraphics(f2, fullfile(out_dir, 'Fig_A2_xy_error_scatter.png'), 'Resolution', 300);

    f3 = figure('Color','w','Position',[100 100 440 440]);
    scatter(J.y_manual_px(valid), J.y_auto_px(valid), 18, 'filled'); hold on;
    mn = min([J.y_manual_px(valid); J.y_auto_px(valid)], [], 'omitnan');
    mx = max([J.y_manual_px(valid); J.y_auto_px(valid)], [], 'omitnan');
    plot([mn mx], [mn mx], '--', 'LineWidth', 1); axis equal; grid on;
    xlabel('Manual apex y (px)'); ylabel('Automated apex y (px)');
    title('Manual vs automated apex y');
    exportgraphics(f3, fullfile(out_dir, 'Fig_A3_manual_vs_auto_y.png'), 'Resolution', 300);

    f4 = figure('Color','w','Position',[100 100 900 320]);
    plot(J.time_s(valid)/60, J.euclid_px(valid), '-', 'LineWidth', 1.2); grid on;
    xlabel('Time (min)'); ylabel('Euclidean localization error (px)');
    title('Frame-level localization error over time');
    exportgraphics(f4, fullfile(out_dir, 'Fig_A4_error_over_time.png'), 'Resolution', 300);

    if has_visibility
        keep = valid & strlength(J.visibility_label) > 0;
        if any(keep)
            f5 = figure('Color','w','Position',[100 100 520 380]);
            boxchart(categorical(J.visibility_label(keep)), J.euclid_px(keep));
            xlabel('Visibility class'); ylabel('Euclidean localization error (px)');
            title('Localization error by visibility class'); grid on;
            exportgraphics(f5, fullfile(out_dir, 'Fig_A5_error_by_visibility.png'), 'Resolution', 300);
        end
    end
end

fprintf('\nSaved Part A outputs to:\n  %s\n', out_dir);

%% ===================== LOCAL FUNCTIONS =====================

end

function name = pick_first_existing(varNames, candidates)
    % Case-insensitive match: try exact first, then lower-case comparison.
    name = '';
    varNamesLower = lower(varNames);
    for ii = 1:numel(candidates)
        % Exact match
        if ismember(candidates{ii}, varNames)
            name = candidates{ii};
            return;
        end
        % Case-insensitive match
        hit = strcmp(lower(candidates{ii}), varNamesLower);
        if any(hit)
            name = varNames{hit};
            return;
        end
    end
end

function check_column_found(found_name, role, varNames, candidates, csv_path)
    % Throw a clear, diagnostic error when a column is not found.
    if ~isempty(found_name)
        return;   % all good
    end
    fprintf('\n======================================================\n');
    fprintf('ERROR: Could not find the "%s" column in:\n  %s\n\n', role, csv_path);
    fprintf('Actual columns in that file (%d total):\n', numel(varNames));
    for ii = 1:numel(varNames)
        fprintf('  %2d. %s\n', ii, varNames{ii});
    end
    fprintf('\nSearched for any of:\n');
    fprintf('  %s\n', strjoin(candidates, ', '));
    fprintf('\nTo fix: add the correct column name to the candidate list\n');
    fprintf('in the USER SETTINGS section at the top of this script,\n');
    fprintf('or rename the column in your CSV to one of the names above.\n');
    fprintf('======================================================\n\n');
    error('Column not found for role "%s". See diagnostic output above.', role);
end

function r = safe_corr(x, y)
    x = x(:); y = y(:);
    ok = isfinite(x) & isfinite(y);
    if sum(ok) < 2
        r = NaN;
    else
        C = corrcoef(x(ok), y(ok));
        r = C(1,2);
    end
end

function ccc = lin_ccc(x, y)
    x = x(:); y = y(:);
    ok = isfinite(x) & isfinite(y);
    x = x(ok); y = y(ok);
    if numel(x) < 2
        ccc = NaN; return;
    end
    mx = mean(x); my = mean(y);
    vx = var(x, 1); vy = var(y, 1);
    covxy = mean((x - mx) .* (y - my));
    ccc = (2 * covxy) / (vx + vy + (mx - my)^2);
end

function bed = load_bedline_struct(matfile)
    bed = struct('enabled', false, 'x1', [], 'y1', [], 'x2', [], 'y2', []);
    if exist(matfile, 'file') ~= 2
        warning('Bedline MAT file not found. Detector export will have NaNs for bed-referenced quantities.');
        return;
    end
    S = load(matfile);
    if all(isfield(S, {'x1','y1','x2','y2'}))
        bed.enabled = true; bed.x1 = S.x1; bed.y1 = S.y1; bed.x2 = S.x2; bed.y2 = S.y2; return;
    end
    nestedNames = {'bed','bedline','bed_line','bedLine'};
    for i = 1:numel(nestedNames)
        nm = nestedNames{i};
        if isfield(S, nm)
            b = S.(nm);
            if isstruct(b) && all(isfield(b, {'x1','y1','x2','y2'}))
                bed.enabled = true; bed.x1 = b.x1; bed.y1 = b.y1; bed.x2 = b.x2; bed.y2 = b.y2; return;
            end
            if isnumeric(b) && ismatrix(b) && size(b,2)==2 && size(b,1)>=2
                bed.enabled = true; bed.x1 = b(1,1); bed.y1 = b(1,2); bed.x2 = b(end,1); bed.y2 = b(end,2); return;
            end
        end
    end
    if isfield(S, 'bedModel')
        bm = S.bedModel;
        if isstruct(bm) && all(isfield(bm, {'p1','p2'}))
            p1 = bm.p1(:)'; p2 = bm.p2(:)';
            bed.enabled = true; bed.x1 = p1(1); bed.y1 = p1(2); bed.x2 = p2(1); bed.y2 = p2(2); return;
        end
    end
    if isfield(S, 'linePts')
        P = S.linePts;
        if isnumeric(P) && ismatrix(P) && size(P,2)==2 && size(P,1)>=2
            bed.enabled = true; bed.x1 = P(1,1); bed.y1 = P(1,2); bed.x2 = P(end,1); bed.y2 = P(end,2); return;
        end
    end
    warning('Could not parse bedline MAT file. Detector export will have NaNs for bed-referenced quantities.');
end

function yb = bed_y_at_x(bed, x)
    if ~bed.enabled, yb = NaN; return; end
    if abs(bed.x2 - bed.x1) < eps
        yb = mean([bed.y1 bed.y2]);
    else
        m = (bed.y2 - bed.y1) / (bed.x2 - bed.x1);
        yb = bed.y1 + m * (x - bed.x1);
    end
end
