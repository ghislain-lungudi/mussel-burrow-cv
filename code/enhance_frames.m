function enhance_frames(d)
if nargin<1, d=2; end
assert(isscalar(d) && ismember(d,1:3));
root=fileparts(mfilename('fullpath'));

% Batch-enhance UNDEREXPOSED uint16 TIFF time-lapse frames and save to a new folder.
% Purpose: Make images bright enough to draw ROI + improve tracking reliability.
%
% Core pipeline (global/stable across trial):
%   1) Global percentile stretch using calibration from first N frames
%   2) Shadow lift (log)
%   3) Gamma correction
%   4) Optional CLAHE (adapthisteq)
%   5) Optional denoise (median)
%
% Output: enhanced TIFFs in outFolder with same filenames (resume-safe option).



%% ---------------- USER SETTINGS ----------------
inFolder = fullfile(root,sprintf('Dataset %d',d));
pattern   = 'B*.tif';          % <-- your filename pattern
outFolder = fullfile(root,'Reanalysis',sprintf('Dataset %d',d),'Enhanced');

% Output format
save_as_uint16 = true;             % true: uint16 TIFF (recommended); false: uint8 TIFF
tiff_compression = 'lzw';          % 'lzw' (good), 'none' (fast), 'deflate' (smaller/slower)

% Resume behavior
skip_if_exists = true;             % if output file exists, skip it

% Calibration (prevents flicker)
calib_num_frames = 30;             % 20–60 typical

% Global percentile stretch bounds (ignore extreme tails)
pLow  = 0.10;                      % 0.05–0.5
pHigh = 99.90;                     % 99.5–99.95

% Shadow lift
use_log  = true;
log_gain = 150;                    % 50–300 (bigger = brighter shadows)

% Gamma correction
gamma_val = 0.55;                  % 0.40–0.80 (smaller = brighter)

% CLAHE (contrast enhancement after lift)
use_clahe = true;                  % requires Image Processing Toolbox
clahe_clip  = 0.02;                % 0.01–0.05
clahe_tiles = [8 8];

% Denoising
use_median = true;
median_k   = 3;                    % 3 or 5

% Optional: per-frame stretch (NOT recommended, can flicker)
use_per_frame_percentiles = false; % keep false for stable long trials

% Quick sanity check outputs
write_preview_montage = true;
preview_frames = [1 2 3 4 5 6 7 8 9 10]; % which frames to show before/after

%% ---------------- LIST FILES ----------------
if ~isfolder(inFolder), error('Input folder not found: %s', inFolder); end
files = dir(fullfile(inFolder, pattern));
if isempty(files), error('No files found: %s', fullfile(inFolder, pattern)); end

% natural-ish numeric sort
names = {files.name}';
numericKeys = nan(numel(names),1);
for k = 1:numel(names)
    tok = regexp(names{k}, '\d+', 'match');
    if ~isempty(tok), numericKeys(k) = str2double(tok{end}); end
end
if all(isnan(numericKeys))
    [~, idx] = sort(names);
else
    nanFlag = isnan(numericKeys);
    sortMat = [double(nanFlag), numericKeys, (1:numel(names))'];
    [~, idx] = sortrows(sortMat,[1 2 3]);
end
files = files(idx);
N = numel(files);

fprintf('Found %d frames.\n', N);

if ~exist(outFolder,'dir'), mkdir(outFolder); end

%% ---------------- CALIBRATE GLOBAL MAPPING ----------------
fprintf('Calibrating global intensity map from first %d frames...\n', min(calib_num_frames, N));
[cal_lo, cal_hi] = calibratePercentiles(files, inFolder, calib_num_frames, pLow, pHigh);

fprintf('Calibration percentiles: lo=%.3f | hi=%.3f (raw intensity units)\n', cal_lo, cal_hi);
if cal_hi <= cal_lo + 1
    warning('Calibration hi/lo too close. Images may be extremely dark or flat.');
end

%% ---------------- PROCESS LOOP ----------------
tStart = tic;
nDone = 0;
for i = 1:N
    inPath  = fullfile(inFolder, files(i).name);
    outPath = fullfile(outFolder, files(i).name);

    if skip_if_exists && exist(outPath,'file')==2
        continue;
    end

    I = ensureGrayscale(imread(inPath));  % keep uint16
    I = double(I);

    if use_per_frame_percentiles
        lo = prctile(I(:), pLow);
        hi = prctile(I(:), pHigh);
    else
        lo = cal_lo;
        hi = cal_hi;
    end

    I01 = (I - lo) ./ max(hi - lo, 1e-9);
    I01 = min(max(I01, 0), 1);

    if use_log
        a = log_gain;
        I01 = log1p(a*I01) ./ log1p(a);
    end

    if isfinite(gamma_val) && gamma_val > 0
        I01 = I01 .^ gamma_val;
    end

    if use_clahe && exist('adapthisteq','file')==2
        try
            I01 = adapthisteq(I01, 'ClipLimit', clahe_clip, 'NumTiles', clahe_tiles);
        catch
        end
    end

    if use_median && exist('medfilt2','file')==2 && median_k > 1
        try
            I01 = medfilt2(I01, [median_k median_k], 'symmetric');
        catch
        end
    end

    if save_as_uint16
        Iout = uint16(round(I01 * 65535));
    else
        Iout = uint8(round(I01 * 255));
    end

    try
        imwrite(Iout, outPath, 'tif', 'Compression', tiff_compression);
    catch
        % fallback if compression option unsupported
        imwrite(Iout, outPath, 'tif');
    end

    nDone = nDone + 1;
    if mod(nDone, 200)==0
        fprintf('Processed %d/%d (%.1f%%). Elapsed %.1f min\n', nDone, N, 100*nDone/N, toc(tStart)/60);
    end
end

fprintf('DONE. Wrote %d enhanced frames to:\n  %s\n', nDone, outFolder);

%% ---------------- OPTIONAL PREVIEW MONTAGE ----------------
if write_preview_montage
    preview_frames = preview_frames(preview_frames>=1 & preview_frames<=N);
    if ~isempty(preview_frames)
        B = {};
        A = {};
        for k = 1:numel(preview_frames)
            ii = preview_frames(k);
            inPath  = fullfile(inFolder, files(ii).name);
            outPath = fullfile(outFolder, files(ii).name);

            Ib = ensureGrayscale(imread(inPath));
            Ib = mat2gray(double(Ib)); % just for display
            B{end+1} = Ib; %#ok<AGROW>

            if exist(outPath,'file')==2
                Ia = ensureGrayscale(imread(outPath));
                Ia = mat2gray(double(Ia));
            else
                Ia = Ib;
            end
            A{end+1} = Ia; %#ok<AGROW>
        end

        figure('Color','w','Name','Before (top) vs After (bottom)');
        subplot(2,1,1);
        imshow(makeMontage(B),[]);
        title('BEFORE (raw uint16)');
        subplot(2,1,2);
        imshow(makeMontage(A),[]);
        title('AFTER (enhanced)');
    end
end

%% ---------------- LOCAL FUNCTIONS ----------------
end

function Ig = ensureGrayscale(I)
dims = ndims(I);
if dims == 3
    Ig = I(:,:,1);
else
    Ig = I;
end
end

function [lo, hi] = calibratePercentiles(files, inFolder, calib_num_frames, pLow, pHigh)
N = min(calib_num_frames, numel(files));
vals = [];
maxKeep = 2e6; % cap memory

for i = 1:N
    fname = fullfile(inFolder, files(i).name);
    I = ensureGrayscale(imread(fname));
    I = double(I(:));

    if isempty(I), continue; end
    % random subsample for speed
    if numel(I) > 250000
        idx = randperm(numel(I), 250000);
        I = I(idx);
    end

    vals = [vals; I]; %#ok<AGROW>
    if numel(vals) > maxKeep
        vals = vals(end-maxKeep+1:end);
    end
end

if isempty(vals)
    lo = 0;
    hi = double(intmax('uint16'));
    return;
end

lo = prctile(vals, pLow);
hi = prctile(vals, pHigh);

% sanity
if hi <= lo + 1
    lo = min(vals);
    hi = max(vals);
end
if hi <= lo + 1
    lo = 0;
    hi = double(intmax('uint16'));
end
end

function M = makeMontage(cellImgs)
% quick montage without toolbox dependency
n = numel(cellImgs);
if n==0, M = []; return; end
h = size(cellImgs{1},1);
w = size(cellImgs{1},2);
cols = min(n, 5);
rows = ceil(n/cols);
M = zeros(rows*h, cols*w);
for i = 1:n
    r = floor((i-1)/cols);
    c = mod((i-1), cols);
    I = cellImgs{i};
    I = imresize(I, [h w]); % safety
    M(r*h+1:(r+1)*h, c*w+1:(c+1)*w) = I;
end
end
