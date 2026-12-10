%% Standard gain horns: Ludwig-3 co-/cross-polarisation
%  theory (Balanis) vs HFSS vs measurement
%
% Reads:  Theory_Results/theory_horns.mat                         (struct T, from Problem1.m)
%         Simulation_Results/Problem1_Ludwig/<band>/Directivity_2D_*.csv
%             columns: Freq [GHz], Phi [deg], Theta [deg], dB(DirTotal), dB(DirL3Y)
%             one file per frequency, phi = 0 and 90 deg -> co-pol
%         Simulation_Results/Problem1_Ludwig/<band>/Crosspolar_L3X.csv
%             columns: Theta [deg], then one column per frequency/phi, e.g.
%             "dB(DirL3X) [] - Freq='26.5GHz' Phi='90deg'"  -> cross-pol
%             (frequency and phi are only given in the header; columns of other
%              quantities are ignored)
%         Measurement_Results/...  (.mat from prepare_measurement.m, columns
%                                   DirTotal / DirCo / DirCx, Ludwig-3)
% Writes: pattern plots and a co/cross-pol metrics table per horn to plotresults/
%
% A horn whose HFSS files are not there yet is skipped with a warning.
clear; close all; clc;

%% ---- Configuration -------------------------------------------------------
cfg.theoryFile = fullfile('Theory_Results','theory_horns.mat');
cfg.outDir     = 'plotresults';
%cfg.formats    = {'png','pdf'};
cfg.formats    = {'png'};
cfg.fTolGHz    = 0.06;                      % max mismatch when pairing frequencies
cfg.phiCuts    = [0 90];                    % plotted phi cuts [deg] (left, right)
cfg.dynRange   = 70;                        % plotted dynamic range [dB]
cfg.xpdBeam    = 10;                        % XPD evaluated inside the -X dB co-pol beam
cfg.showTheory = true;                      % plot Balanis co-pol as reference

% One entry per horn; name must match T(n).name in the .mat file.
% coName/cxName: HFSS quantities used as co-/cross-pol (Ludwig-3, depends on
% the polarisation of the horn in the HFSS model).
ludDir = fullfile('Simulation_Results','Problem1_Ludwig');
src(1).name   = 'Ka-band';
src(1).hfssCo = fullfile(ludDir,'Ka','Directivity_2D_*.csv');
src(1).hfssCx = fullfile(ludDir,'Ka','Crosspolar_L3X.csv');
src(1).coName = 'DirL3Y';  src(1).cxName = 'DirL3X';     % y-polarised horn
src(1).meas   = fullfile('Measurement_Results','NSI_SGH_Group2','NSI_SGH_Group2_FF.mat');
src(2).name   = 'C-band';
src(2).hfssCo = fullfile(ludDir,'C','Directivity_C_2D_*.csv');
src(2).hfssCx = fullfile(ludDir,'C','Crosspolar_L3X.csv');
src(2).coName = 'DirL3Y';  src(2).cxName = 'DirL3X';     % y-polarised horn
src(2).meas   = fullfile('Measurement_Results','C_band','C_band_FF.mat');

colT = [0 0 0];  colH = [0 0.35 0.85];  colM = [0.85 0.2 0.1];

%% ---- Load theory ---------------------------------------------------------
if ~exist(cfg.outDir,'dir'), mkdir(cfg.outDir); end
L = load(cfg.theoryFile,'T');  T = L.T;

%% ---- Main loop over horns -----------------------------------------------
for n = 1:numel(src)
    s = src(n);
    if isempty(dir(s.hfssCo))
        warning('%s: no HFSS Ludwig-3 data (%s), skipped', s.name, s.hfssCo);
        continue
    end
    iT = find(strcmp({T.name}, s.name), 1);
    if isempty(iT), error('No theory data for "%s" in %s', s.name, cfg.theoryFile); end
    th = T(iT);

    H   = readCuts(s.hfssCo);                       % e.g. [DirTotal DirL3Y]
    iCo = find(strcmp(H.qnames, s.coName), 1);
    if isempty(iCo), error('No %s column in %s', s.coName, s.hfssCo); end
    X = [];
    if isfile(s.hfssCx), X = readCrossFile(s.hfssCx, s.cxName);
    else, warning('%s: no cross-pol file %s', s.name, s.hfssCx); end
    M = loadMeasurement(s.meas);                    % [DirTotal DirCo DirCx]
    if ~isempty(M)
        iMco = find(strcmp(M.qnames,'DirCo'),1);  iMcx = find(strcmp(M.qnames,'DirCx'),1);
    end

    tag  = [matlab.lang.makeValidName(s.name) '_Ludwig3'];
    rows = cell(0,8);

    % ---- Pattern cuts, one figure per frequency ----
    for m = 1:numel(th.f)
        fG  = th.f(m)/1e9;
        fig = figure('Name',sprintf('%s Ludwig-3 %.2f GHz',s.name,fG), ...
                     'Position',[100 100 1200 520]);
        for p = 1:numel(cfg.phiCuts)
            phi = cfg.phiCuts(p);
            ax  = subplot(1,numel(cfg.phiCuts),p); hold(ax,'on'); grid(ax,'on');
            peak = -Inf;

            % Theory co-pol (theory struct holds the H-plane (phi=0) and E-plane (phi=90) cut)
            if cfg.showTheory
                if phi == 0, Dth = th.DH(m,:); else, Dth = th.DE(m,:); end
                plot(ax, th.th_deg, Dth, '-', 'Color',colT, 'LineWidth',1.0, ...
                     'DisplayName','Theory co-pol');
                peak = max(Dth);
            end

            % HFSS co-pol and cross-pol
            [tH,QH,fH] = getCut(H,fG,phi,cfg.fTolGHz);
            [tX,QX]    = getCut(X,fG,phi,cfg.fTolGHz);
            if ~isempty(tH)
                plot(ax, tH, QH(:,iCo), '-', 'Color',colH, 'LineWidth',1.2, ...
                     'DisplayName',['HFSS co-pol (' s.coName ')']);
                peak = max(peak, max(QH(:,iCo)));
                if ~isempty(tX)
                    plot(ax, tX, QX(:,1), '--', 'Color',colH, 'LineWidth',1.2, ...
                         'DisplayName',['HFSS cross-pol (' s.cxName ')']);
                end
                rows(end+1,:) = xpolRow('HFSS',phi,fH,tH,QH(:,iCo),tX,QX,cfg.xpdBeam); %#ok<AGROW>
            else
                warning('%s: no HFSS co-pol cut at %.2f GHz, phi = %g deg', s.name, fG, phi);
            end

            % Measurement co/cross-pol
            [tM,QM,fM] = getCut(M,fG,phi,cfg.fTolGHz);
            if ~isempty(tM)
                plot(ax, tM, QM(:,iMco), '-', 'Color',colM, 'LineWidth',1.2, ...
                     'DisplayName','Meas. co-pol');
                plot(ax, tM, QM(:,iMcx), '--', 'Color',colM, 'LineWidth',1.2, ...
                     'DisplayName','Meas. cross-pol');
                rows(end+1,:) = xpolRow('Measured',phi,fM,tM,QM(:,iMco),tM,QM(:,iMcx),cfg.xpdBeam); %#ok<AGROW>
                peak = max(peak, max(QM(:,iMco)));
            end

            xlim(ax,[-180 180]); ylim(ax,[peak-cfg.dynRange, peak+3]);
            xticks(ax,-180:45:180);
            xlabel(ax,'\theta [deg]');
            if p == 1   % frequency only once, as a row label left of the first cut
                ylabel(ax,{sprintf('\\bf%.2f GHz',fG), '\rmD [dBi]'});
            else
                ylabel(ax,'D [dBi]');
            end
            title(ax,sprintf('%s, \\phi = %g°',s.name,phi));
            legend(ax,'Location','northeast','FontSize',7,'Interpreter','none');
        end
        saveFig(fig, cfg.outDir, sprintf('%s_%s',tag,fstr(fG)), cfg.formats);
    end

    % ---- Metrics table ----
    Tm = cell2table(rows,'VariableNames', ...
        {'Source','Phi_deg','f_GHz','Co_peak_dBi','Cx_peak_dBi','Cx_beam_dBi','XPD_dB','XPD_boresight_dB'});
    Tm = sortrows(Tm,{'f_GHz','Phi_deg','Source'});
    fprintf('\n===== %s Ludwig-3 (XPD inside -%g dB co-pol beam) =====\n', s.name, cfg.xpdBeam);
    disp(Tm);
    writetable(Tm, fullfile(cfg.outDir, ['metrics_' tag '.csv']));
end

%% ======================= Local functions ==================================
function X = readCrossFile(file, qname)
    % HFSS rectangular-plot export with Theta as the only sweep column and one
    % column per trace; frequency and phi are encoded in the header, e.g.
    %   "dB(DirL3X)_1 [] - Freq='26.5GHz' Phi='0deg'"
    % Only traces of quantity qname are kept; returns the readCuts struct.
    tbl = readtable(file,'VariableNamingRule','preserve');
    vn  = tbl.Properties.VariableNames;
    iT  = find(startsWith(vn,'Theta','IgnoreCase',true),1);
    if isempty(iT), error('%s: no Theta column', file); end
    t = tbl{:,iT};
    if contains(vn{iT},'[rad]'), t = t*180/pi; end

    X.f = []; X.phi = []; X.theta = []; X.Q = []; X.qnames = {qname};
    for c = setdiff(1:numel(vn), iT)
        tok = regexp(vn{c}, ['^dB\((\w+)\)(_\d+)?.*Freq=''([\d.]+)(\w*)''.*' ...
                             'Phi=''([-\d.]+)deg'''], 'tokens','once');
        if isempty(tok)
            warning('%s: cannot parse column "%s", skipped', file, vn{c}); continue
        end
        if ~strcmp(tok{1}, qname)
            fprintf('%s: ignoring column "%s"\n', file, vn{c}); continue
        end
        f = str2double(tok{3});
        switch upper(tok{4})
            case 'MHZ', f = f*1e-3;
            case 'HZ',  f = f*1e-9;
        end
        n = numel(t);
        X.f     = [X.f;     repmat(f, n, 1)];
        X.phi   = [X.phi;   repmat(str2double(tok{5}), n, 1)];
        X.theta = [X.theta; t];
        X.Q     = [X.Q;     tbl{:,c}];
    end
    if isempty(X.f), error('%s: no %s columns found', file, qname); end
    fprintf('Loaded %s from %s: f = %s GHz, phi = %s deg\n', qname, file, ...
            mat2str(unique(X.f).'), mat2str(unique(X.phi).'));
end

function S = readCuts(spec)
    % Reads one file or all files matching a wildcard pattern and concatenates them.
    S = [];
    if isempty(spec), return; end
    d = dir(spec);
    d = d(~[d.isdir]);
    if isempty(d), warning('No files found for: %s', spec); return; end
    for k = 1:numel(d)
        Sk = readCutFile(fullfile(d(k).folder, d(k).name));
        if isempty(S)
            S = Sk;
        else
            if ~isequal(S.qnames, Sk.qnames)
                error('%s: columns differ from the other files in %s', d(k).name, spec);
            end
            S.f = [S.f; Sk.f];  S.phi = [S.phi; Sk.phi];
            S.theta = [S.theta; Sk.theta];  S.Q = [S.Q; Sk.Q];
        end
    end
    fprintf('Loaded %d file(s) for %s: f = %s GHz, quantities %s\n', numel(d), spec, ...
            mat2str(unique(S.f).'), strjoin(S.qnames,', '));
end

function S = readCutFile(file)
    % HFSS cut export: columns Freq, Phi, Theta, then one or more dB quantities
    tbl = readtable(file,'VariableNamingRule','preserve');
    vn  = tbl.Properties.VariableNames;
    iF  = find(startsWith(vn,'Freq', 'IgnoreCase',true),1);
    iP  = find(startsWith(vn,'Phi',  'IgnoreCase',true),1);
    iT  = find(startsWith(vn,'Theta','IgnoreCase',true),1);
    if isempty(iF) || isempty(iP) || isempty(iT)
        error('%s: need Freq, Phi and Theta columns', file);
    end
    iQ = setdiff(1:numel(vn), [iF iP iT], 'stable');

    fs = 1;
    if contains(vn{iF},'[MHz]'), fs = 1e-3; elseif contains(vn{iF},'[Hz]'), fs = 1e-9; end
    as = 1; if contains(vn{iT},'[rad]'), as = 180/pi; end

    S.f      = tbl{:,iF}*fs;
    S.phi    = tbl{:,iP}*as;
    S.theta  = tbl{:,iT}*as;
    S.Q      = tbl{:,iQ};
    S.qnames = regexprep(vn(iQ),'^dB\((.*)\).*$','$1');
end

function S = loadMeasurement(file)
    % .mat written by prepare_measurement.m (variable S)
    S = [];
    if isempty(file), return; end
    if ~isfile(file)
        warning('%s not found - run prepare_measurement.m first; plotting without measurement', file);
        return
    end
    L = load(file,'S');
    S = L.S;
    S.qnames = regexprep(S.qnames,'^dB\((.*)\).*$','$1');
    fprintf('Loaded measurement %s: f = %s GHz\n', file, mat2str(unique(S.f).'));
end

function [t,Q,fAct] = getCut(S,fGHz,phi,tol)
    % Extract one phi-cut at the frequency closest to fGHz (within tol)
    t = []; Q = []; fAct = NaN;
    if isempty(S), return; end
    fu = unique(S.f);
    [df,i] = min(abs(fu - fGHz));
    if df > tol, return; end
    fAct = fu(i);
    sel = abs(S.f - fAct) < 1e-9 & abs(mod(S.phi - phi + 180,360) - 180) < 1e-6;
    if ~any(sel), return; end
    [t,o] = sort(S.theta(sel));
    Qs = S.Q(sel,:);  Q = Qs(o,:);
end

function r = xpolRow(srcName,phi,fG,tc,Dco,tx,Dcx,beamdB)
    % Co-pol peak, cross-pol peak (whole cut and inside the -beamdB co-pol beam),
    % XPD = Co_peak - Cx_beam, and XPD on boresight (theta = 0)
    tc = tc(:); Dco = Dco(:);
    [cp,i0] = max(Dco);
    if isempty(tx)
        r = {srcName, phi, fG, cp, NaN, NaN, NaN, NaN}; return
    end
    tx = tx(:); Dcx = Dcx(:);
    % contiguous main beam around the peak down to -beamdB
    iL = i0; while iL > 1          && Dco(iL-1) >= cp - beamdB, iL = iL - 1; end
    iR = i0; while iR < numel(Dco) && Dco(iR+1) >= cp - beamdB, iR = iR + 1; end
    inBeam = tx >= tc(iL) & tx <= tc(iR);
    cxBeam = max(Dcx(inBeam));
    if isempty(cxBeam), cxBeam = NaN; end
    xpd0 = interp1(tc,Dco,0) - interp1(tx,Dcx,0);
    r = {srcName, phi, fG, cp, max(Dcx), cxBeam, cp - cxBeam, xpd0};
end

function str = fstr(fG)
    str = strrep(sprintf('%.2fGHz',fG),'.','p');   % 26.50 GHz -> 26p50GHz
end

function saveFig(fig,outDir,base,formats)
    for k = 1:numel(formats)
        fn = fullfile(outDir,[base '.' formats{k}]);
        switch formats{k}
            case 'fig', savefig(fig,fn);
            case 'pdf', exportgraphics(fig,fn,'ContentType','vector');
            otherwise,  exportgraphics(fig,fn,'Resolution',300);
        end
    end
end
