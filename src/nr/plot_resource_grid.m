% =========================================================================
%  plot_resource_grid.m
%  NR リソースグリッドの可視化 (PDSCH / PDCCH / PBCH 対応)
%
%  RE タイプ・チャンネル種別を色分けして 1 スロット分のグリッドを表示する。
%  複数チャンネルを同一グリッド上に重ね合わせる場合は cell 配列で渡す。
%
%  カラースキーム:
%    PDSCH  データ : 青
%    PDSCH  DMRS   : 水色
%    PDCCH  データ : 緑
%    PDCCH  DMRS   : 薄緑
%    PBCH   データ : 橙
%    PBCH   DMRS   : 薄橙
%    PSS            : 紫
%    SSS            : 薄紫
%    未割り当て     : 白
%
%  Inputs:
%   sig_in  - generate_*_waveform の出力 struct、または struct の cell 配列。
%             各 struct は以下のフィールドを持つ:
%               .channelType   "PDSCH" | "PDCCH" | "PBCH"
%               .carrier       nrCarrierConfig
%               .refGrid       リソースグリッド (Nsc × Nsym × Nlayers)
%               .dataIndices   データ RE の線形インデックス or subscript
%               .dmrsIndices   DMRS RE の線形インデックス or subscript
%               .modulation    変調方式文字列
%             PBCH の場合は追加で:
%               .pssIndices    PSS RE インデックス (省略可)
%               .sssIndices    SSS RE インデックス (省略可)
%
%   layer   - (optional) 表示レイヤ番号、1 始まり (default: 1)
%
%  Usage:
%   plot_resource_grid(sig_pdsch)
%   plot_resource_grid(sig_pdcch, 1)
%   plot_resource_grid({sig_pdsch, sig_pdcch})   % 複数チャンネル重ね合わせ
% =========================================================================
function plot_resource_grid(sig_in, layer)

if nargin < 2
    layer = 1;
end

% ── 入力を cell 配列に統一 ───────────────────────────────────────────────
if isstruct(sig_in)
    sig_list = {sig_in};
elseif iscell(sig_in)
    sig_list = sig_in;
else
    error('plot_resource_grid: sig_in は struct または struct の cell 配列にしてください。');
end

% ── グリッドサイズを最初の要素から取得 ───────────────────────────────────
carrier     = sig_list{1}.carrier;
grid0       = sig_list{1}.refGrid(:, :, layer);
[nSC, nSym] = size(grid0);
nRB         = carrier.NSizeGrid;

% ── タイプコード定義 ──────────────────────────────────────────────────────
%  0: 未割り当て
%  1: PDSCH データ   2: PDSCH DMRS
%  3: PDCCH データ   4: PDCCH DMRS
%  5: PBCH データ    6: PBCH DMRS
%  7: PSS            8: SSS
TYPE_NONE       = 0;
TYPE_PDSCH_DATA = 1;  TYPE_PDSCH_DMRS = 2;
TYPE_PDCCH_DATA = 3;  TYPE_PDCCH_DMRS = 4;
TYPE_PBCH_DATA  = 5;  TYPE_PBCH_DMRS  = 6;
TYPE_PSS        = 7;  TYPE_SSS        = 8;

typeMap = zeros(nSC, nSym);

% ── 各チャンネルの RE をマップへ書き込む ─────────────────────────────────
for k = 1:numel(sig_list)
    s = sig_list{k};

    switch upper(string(s.channelType))
        case "PDSCH"
            t_data = TYPE_PDSCH_DATA;
            t_dmrs = TYPE_PDSCH_DMRS;
        case "PDCCH"
            t_data = TYPE_PDCCH_DATA;
            t_dmrs = TYPE_PDCCH_DMRS;
        case "PBCH"
            t_data = TYPE_PBCH_DATA;
            t_dmrs = TYPE_PBCH_DMRS;
        otherwise
            warning('plot_resource_grid: 未知のチャンネルタイプ "%s" は汎用色で表示します。', ...
                    s.channelType);
            t_data = TYPE_PDSCH_DATA;
            t_dmrs = TYPE_PDSCH_DMRS;
    end

    typeMap = write_re(typeMap, s.dataIndices, t_data, nSC, nSym, layer);
    typeMap = write_re(typeMap, s.dmrsIndices, t_dmrs, nSC, nSym, layer);

    % PSS / SSS (PBCH のみ、フィールドが存在する場合)
    if isfield(s, 'pssIndices') && ~isempty(s.pssIndices)
        typeMap = write_re(typeMap, s.pssIndices, TYPE_PSS, nSC, nSym, layer);
    end
    if isfield(s, 'sssIndices') && ~isempty(s.sssIndices)
        typeMap = write_re(typeMap, s.sssIndices, TYPE_SSS, nSC, nSym, layer);
    end
end

% ── カラーマップ (タイプコード順、index = tcode + 1) ─────────────────────
cmap = [
    1.00 1.00 1.00;   % 0: 未割り当て  (白)
    0.20 0.45 0.80;   % 1: PDSCH データ (青)
    0.55 0.80 1.00;   % 2: PDSCH DMRS  (水色)
    0.15 0.65 0.30;   % 3: PDCCH データ (緑)
    0.65 0.92 0.65;   % 4: PDCCH DMRS  (薄緑)
    0.90 0.55 0.10;   % 5: PBCH データ  (橙)
    1.00 0.82 0.50;   % 6: PBCH DMRS   (薄橙)
    0.65 0.15 0.75;   % 7: PSS         (紫)
    0.88 0.65 0.92;   % 8: SSS         (薄紫)
];

% ── 描画 ─────────────────────────────────────────────────────────────────
figure('Name', 'NR Resource Grid', 'NumberTitle', 'off', ...
       'Color', 'w', 'Position', [100 100 960 640]);

imagesc((0:nSym-1), (0:nSC-1), typeMap);
colormap(gca, cmap);
clim([0 8]);

% ── RB 境界線 ────────────────────────────────────────────────────────────
hold on;
for rb = 1:nRB-1
    yline(rb*12 - 0.5, 'Color', [0.75 0.75 0.75], 'LineWidth', 0.3, 'Alpha', 0.6);
end
hold off;

% ── 軸ラベル ─────────────────────────────────────────────────────────────
xlabel('OFDMシンボル番号 (スロット内)', 'FontSize', 11);
ylabel(sprintf('サブキャリア番号 (0 – %d)', nSC-1), 'FontSize', 11);
set(gca, 'YDir', 'normal', 'TickDir', 'out', 'FontSize', 10, 'Box', 'off');
xticks(0:nSym-1);

% ── タイトル ─────────────────────────────────────────────────────────────
chNames = cellfun(@(s) upper(string(s.channelType)), sig_list, ...
                  'UniformOutput', false);
chStr  = strjoin([chNames{:}], ' + ');
scsStr = sprintf('%d kHz', carrier.SubcarrierSpacing);
bwStr  = sprintf('%d RB', nRB);
title(sprintf('NR リソースグリッド  |  %s  |  SCS=%s  BW=%s  Layer %d', ...
              chStr, scsStr, bwStr, layer), 'FontSize', 12);

% ── 凡例 (実際に使われた RE タイプのみ表示) ──────────────────────────────
label_map = { ...
    TYPE_PDSCH_DATA, 'PDSCH データ'; ...
    TYPE_PDSCH_DMRS, 'PDSCH DMRS';   ...
    TYPE_PDCCH_DATA, 'PDCCH データ'; ...
    TYPE_PDCCH_DMRS, 'PDCCH DMRS';   ...
    TYPE_PBCH_DATA,  'PBCH データ';  ...
    TYPE_PBCH_DMRS,  'PBCH DMRS';    ...
    TYPE_PSS,        'PSS';           ...
    TYPE_SSS,        'SSS';           ...
};
legend_handles = [];
for r = 1:size(label_map, 1)
    tcode = label_map{r,1};
    if any(typeMap(:) == tcode)
        h = patch(NaN, NaN, cmap(tcode+1,:), ...
                  'EdgeColor', [0.5 0.5 0.5], 'LineWidth', 0.5, ...
                  'DisplayName', label_map{r,2});
        legend_handles(end+1) = h; %#ok<AGROW>
    end
end
h_null = patch(NaN, NaN, cmap(1,:), ...
               'EdgeColor', [0.7 0.7 0.7], 'LineWidth', 0.5, ...
               'DisplayName', '未割り当て RE');
legend_handles(end+1) = h_null;

legend(legend_handles, 'Location', 'southoutside', ...
       'Orientation', 'horizontal', 'FontSize', 10, 'Box', 'off');

% ── RE カウント表示 ───────────────────────────────────────────────────────
fprintf('\n[plot_resource_grid] Layer %d  (%d SC × %d sym)\n', layer, nSC, nSym);
for r = 1:size(label_map, 1)
    tcode = label_map{r,1};
    n     = sum(typeMap(:) == tcode);
    if n > 0
        fprintf('  %-16s: %5d RE\n', label_map{r,2}, n);
    end
end
fprintf('  %-16s: %5d RE\n', '未割り当て', sum(typeMap(:) == TYPE_NONE));
fprintf('  %-16s: %5d RE\n', '合計', nSC*nSym);
fprintf('\n');

end

% =========================================================================
%  ローカル関数: RE インデックスをタイプマップに書き込む
% =========================================================================
function typeMap = write_re(typeMap, idx, tcode, nSC, nSym, layer)

if isempty(idx)
    return;
end

if size(idx, 2) == 3
    % [subcarrier, symbol, layer] の subscript 形式
    mask = idx(:,3) == layer;
    li   = sub2ind([nSC nSym], idx(mask,1), idx(mask,2));
elseif size(idx, 2) == 2
    % [subcarrier, symbol] の subscript 形式 (layer 情報なし)
    li = sub2ind([nSC nSym], idx(:,1), idx(:,2));
else
    % 線形インデックス (層ごとのグリッドに対する 1-D インデックス)
    li = idx(:);
    li = li(li >= 1 & li <= nSC*nSym);
end

typeMap(li) = tcode;

end
