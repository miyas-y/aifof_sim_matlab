% =========================================================================
%  plot_resource_grid.m
%  NR resource grid visualization (PDSCH / PDCCH / PBCH support)
%
%  Displays one slot of the resource grid with RE types and channel kinds
%  color-coded. Pass a cell array to overlay multiple channels on the same
%  grid.
%
%  Color scheme:
%    PDSCH  data : blue
%    PDSCH  DMRS : light blue
%    PDCCH  data : green
%    PDCCH  DMRS : light green
%    PBCH   data : orange
%    PBCH   DMRS : light orange
%    PSS          : purple
%    SSS          : light purple
%    unallocated  : white
%
%  Inputs:
%   sig_in  - output struct from generate_*_waveform, or a cell array of
%             such structs. Each struct must have the following fields:
%               .channelType   "PDSCH" | "PDCCH" | "PBCH"
%               .carrier       nrCarrierConfig
%               .refGrid       resource grid (Nsc x Nsym x Nlayers)
%               .dataIndices   linear indices or subscripts of data REs
%               .dmrsIndices   linear indices or subscripts of DMRS REs
%               .modulation    modulation scheme string
%             For PBCH, the following optional fields are also used:
%               .pssIndices    PSS RE indices (optional)
%               .sssIndices    SSS RE indices (optional)
%
%   layer   - (optional) layer number to display, 1-based (default: 1)
%
%  Usage:
%   plot_resource_grid(sig_pdsch)
%   plot_resource_grid(sig_pdcch, 1)
%   plot_resource_grid({sig_pdsch, sig_pdcch})   % overlay multiple channels
% =========================================================================
function plot_resource_grid(sig_in, layer)

if nargin < 2
    layer = 1;
end

% -- Normalize input to cell array ----------------------------------------
if isstruct(sig_in)
    sig_list = {sig_in};
elseif iscell(sig_in)
    sig_list = sig_in;
else
    error('plot_resource_grid: sig_in must be a struct or a cell array of structs.');
end

% -- Derive grid size from first element ----------------------------------
carrier     = sig_list{1}.carrier;
grid0       = sig_list{1}.refGrid(:, :, layer);
[nSC, nSym] = size(grid0);
nRB         = carrier.NSizeGrid;

% -- Type code definitions ------------------------------------------------
%  0: unallocated
%  1: PDSCH data    2: PDSCH DMRS
%  3: PDCCH data    4: PDCCH DMRS
%  5: PBCH data     6: PBCH DMRS
%  7: PSS           8: SSS
TYPE_NONE       = 0;
TYPE_PDSCH_DATA = 1;  TYPE_PDSCH_DMRS = 2;
TYPE_PDCCH_DATA = 3;  TYPE_PDCCH_DMRS = 4;
TYPE_PBCH_DATA  = 5;  TYPE_PBCH_DMRS  = 6;
TYPE_PSS        = 7;  TYPE_SSS        = 8;

typeMap = zeros(nSC, nSym);

% -- Write each channel's REs into the type map ---------------------------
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
            warning('plot_resource_grid: Unknown channel type "%s"; falling back to generic color.', ...
                    s.channelType);
            t_data = TYPE_PDSCH_DATA;
            t_dmrs = TYPE_PDSCH_DMRS;
    end

    typeMap = write_re(typeMap, s.dataIndices, t_data, nSC, nSym, layer);
    typeMap = write_re(typeMap, s.dmrsIndices, t_dmrs, nSC, nSym, layer);

    % PSS / SSS (PBCH only, when fields exist)
    if isfield(s, 'pssIndices') && ~isempty(s.pssIndices)
        typeMap = write_re(typeMap, s.pssIndices, TYPE_PSS, nSC, nSym, layer);
    end
    if isfield(s, 'sssIndices') && ~isempty(s.sssIndices)
        typeMap = write_re(typeMap, s.sssIndices, TYPE_SSS, nSC, nSym, layer);
    end
end

% -- Colormap (ordered by type code, index = tcode + 1) ------------------
cmap = [
    1.00 1.00 1.00;   % 0: unallocated   (white)
    0.20 0.45 0.80;   % 1: PDSCH data    (blue)
    0.55 0.80 1.00;   % 2: PDSCH DMRS    (light blue)
    0.15 0.65 0.30;   % 3: PDCCH data    (green)
    0.65 0.92 0.65;   % 4: PDCCH DMRS    (light green)
    0.90 0.55 0.10;   % 5: PBCH data     (orange)
    1.00 0.82 0.50;   % 6: PBCH DMRS     (light orange)
    0.65 0.15 0.75;   % 7: PSS           (purple)
    0.88 0.65 0.92;   % 8: SSS           (light purple)
];

% -- Render ---------------------------------------------------------------
figure('Name', 'NR Resource Grid', 'NumberTitle', 'off', ...
       'Color', 'w', 'Position', [100 100 960 640]);

imagesc((0:nSym-1), (0:nSC-1), typeMap);
colormap(gca, cmap);
clim([0 8]);

% -- RB boundary lines ----------------------------------------------------
hold on;
for rb = 1:nRB-1
    yline(rb*12 - 0.5, 'Color', [0.75 0.75 0.75], 'LineWidth', 0.3, 'Alpha', 0.6);
end
hold off;

% -- Axis labels ----------------------------------------------------------
xlabel('OFDM symbol index (within slot)', 'FontSize', 11);
ylabel(sprintf('Subcarrier index (0 - %d)', nSC-1), 'FontSize', 11);
set(gca, 'YDir', 'normal', 'TickDir', 'out', 'FontSize', 10, 'Box', 'off');
xticks(0:nSym-1);

% -- Title ----------------------------------------------------------------
chNames = cellfun(@(s) upper(string(s.channelType)), sig_list, ...
                  'UniformOutput', false);
chStr  = strjoin([chNames{:}], ' + ');
scsStr = sprintf('%d kHz', carrier.SubcarrierSpacing);
bwStr  = sprintf('%d RB', nRB);
title(sprintf('NR Resource Grid  |  %s  |  SCS=%s  BW=%s  Layer %d', ...
              chStr, scsStr, bwStr, layer), 'FontSize', 12);

% -- Legend (only show RE types actually present) -------------------------
label_map = { ...
    TYPE_PDSCH_DATA, 'PDSCH data'; ...
    TYPE_PDSCH_DMRS, 'PDSCH DMRS';  ...
    TYPE_PDCCH_DATA, 'PDCCH data'; ...
    TYPE_PDCCH_DMRS, 'PDCCH DMRS';  ...
    TYPE_PBCH_DATA,  'PBCH data';   ...
    TYPE_PBCH_DMRS,  'PBCH DMRS';   ...
    TYPE_PSS,        'PSS';          ...
    TYPE_SSS,        'SSS';          ...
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
               'DisplayName', 'Unallocated RE');
legend_handles(end+1) = h_null;

legend(legend_handles, 'Location', 'southoutside', ...
       'Orientation', 'horizontal', 'FontSize', 10, 'Box', 'off');

% -- RE count summary -----------------------------------------------------
fprintf('\n[plot_resource_grid] Layer %d  (%d SC x %d sym)\n', layer, nSC, nSym);
for r = 1:size(label_map, 1)
    tcode = label_map{r,1};
    n     = sum(typeMap(:) == tcode);
    if n > 0
        fprintf('  %-16s: %5d RE\n', label_map{r,2}, n);
    end
end
fprintf('  %-16s: %5d RE\n', 'Unallocated', sum(typeMap(:) == TYPE_NONE));
fprintf('  %-16s: %5d RE\n', 'Total', nSC*nSym);
fprintf('\n');

end

% =========================================================================
%  Local function: write RE indices into the type map
% =========================================================================
function typeMap = write_re(typeMap, idx, tcode, nSC, nSym, layer)

if isempty(idx)
    return;
end

if size(idx, 2) == 3
    % subscript format [subcarrier, symbol, layer]
    mask = idx(:,3) == layer;
    li   = sub2ind([nSC nSym], idx(mask,1), idx(mask,2));
elseif size(idx, 2) == 2
    % subscript format [subcarrier, symbol] (no layer info)
    li = sub2ind([nSC nSym], idx(:,1), idx(:,2));
else
    % linear index into the per-layer grid (1-D)
    li = idx(:);
    li = li(li >= 1 & li <= nSC*nSym);
end

typeMap(li) = tcode;

end
