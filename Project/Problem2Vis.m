%% Part 2: 5-element OEWG array at 30 GHz -- HFSS pattern plots (Q1-Q3)
% Reads HFSS cut exports with columns
%   Freq [GHz], Phi [deg], Theta [deg], dB(DirL3X), dB(DirL3Y)
% from Simulation_Results/Problem2/ and writes fig_p2_q1/q2/q3 (.png/.pdf).
clear; close all; clc;

%% ---- Configuration -------------------------------------------------------
dataDir  = fullfile('Simulation_Results','Problem2');
fUniform = fullfile(dataDir,'Directivity_Y_X_OhneTaper.csv');      % Q1
fCheb    = fullfile(dataDir,'Directivity_Y_X_MitAmpTaper.csv');    % Q2 (put the 32 dB export here)
fScan    = fullfile(dataDir,'Directivity_Y_X_MitPhaseTaper.csv');  % Q3
outDir   = 'plotresults';
sllReq   = 30;            % required first-SLL suppression [dB]
scanDeg  = 30;            % scan angle for Q3 [deg]
if ~exist(outDir,'dir'), mkdir(outDir); end

U = readP2(fUniform);  C = readP2(fCheb);  S = readP2(fScan);

%% ---- Q1: uniform array, co/cross-pol in phi = 0 and phi = 90 -------------
fig = figure('Position',[100 100 1100 380]);
phis = [0 90];
for p = 1:2
    ax = subplot(1,2,p); hold(ax,'on'); grid(ax,'on');
    [t,co,cx] = getCut(U,phis(p));
    plot(ax,t,co,'-','Color',[0 0.35 0.85],'LineWidth',1.3,'DisplayName','Co-pol (DirL3Y)');
    plot(ax,t,cx,'--','Color',[0.85 0.2 0.1],'LineWidth',1.1,'DisplayName','Cross-pol (DirL3X)');
    xlim(ax,[-180 180]); xticks(ax,-180:60:180); ylim(ax,[-60 20]);
    xlabel(ax,'\theta [deg]'); ylabel(ax,'Directivity [dBi]');
    title(ax,sprintf('\\phi = %d°',phis(p)));
    legend(ax,'Location','northeast');
end
saveFig(fig,outDir,'fig_p2_q1_uniform');
[~,coU90] = getCut(U,90);
fprintf('Q1 uniform: D0 = %.2f dBi\n', max(coU90));

%% ---- Q2: Chebyshev taper, markers for on-axis and first SLLs ---------------
fig = figure('Position',[100 100 900 380]); ax = gca; hold(ax,'on'); grid(ax,'on');
[tu,cou] = getCut(U,90);
[t,co]   = getCut(C,90);
plot(ax,tu,cou,'-','Color',[0.6 0.6 0.6],'LineWidth',1.0,'DisplayName','Uniform (Q1)');
plot(ax,t,co,'-','Color',[0 0.35 0.85],'LineWidth',1.4,'DisplayName','Chebyshev, co-pol');

[pk,i0] = max(co);
plot(ax,t(i0),pk,'ko','MarkerFaceColor','k','MarkerSize',7, ...
     'DisplayName',sprintf('On-axis: %.2f dBi',pk));
% first side lobe on each side = first local maximum after the first null
for side = [-1 1]
    k = firstSideLobe(co,i0,side);
    if ~isempty(k)
        plot(ax,t(k),co(k),'v','Color',[0.85 0.2 0.1],'MarkerFaceColor',[0.85 0.2 0.1], ...
             'MarkerSize',7,'DisplayName',sprintf('1st SLL at %+.0f°: %.2f dB',t(k),co(k)-pk));
        fprintf('Q2: first SLL at %+.0f deg = %.2f dB\n', t(k), co(k)-pk);
    end
end
yline(ax,pk-sllReq,'--','Color',[0.35 0.35 0.35],'HandleVisibility','off');
text(ax,-88,pk-sllReq+1.5,sprintf('peak - %d dB',sllReq),'FontSize',8,'Color',[0.35 0.35 0.35]);
xlim(ax,[-90 90]); xticks(ax,-90:30:90); ylim(ax,[-40 20]);
xlabel(ax,'\theta [deg] (\phi = 90°)'); ylabel(ax,'Directivity [dBi]');
legend(ax,'Location','eastoutside');
saveFig(fig,outDir,'fig_p2_q2_chebyshev');
fprintf('Q2: D0 = %.2f dBi, taper loss = %.2f dB\n', pk, max(cou)-pk);

%% ---- Q3: beam scanned to 30 deg --------------------------------------------
fig = figure('Position',[100 100 900 380]); ax = gca; hold(ax,'on'); grid(ax,'on');
[t,co,cx] = getCut(S,90);
plot(ax,tu,cou,'-','Color',[0.6 0.6 0.6],'LineWidth',1.0, ...
     'DisplayName',sprintf('Broadside (Q1), D_0 = %.2f dBi',max(cou)));
plot(ax,t,co,'-','Color',[0 0.35 0.85],'LineWidth',1.4, ...
     'DisplayName',sprintf('Scanned to %d°, D_0 = %.2f dBi',scanDeg,max(co)));
plot(ax,t,cx,'--','Color',[0.85 0.2 0.1],'LineWidth',1.0,'DisplayName','Scanned, cross-pol');
xline(ax,scanDeg,'--','Color',[0.35 0.35 0.35],'HandleVisibility','off');
xlim(ax,[-90 90]); xticks(ax,-90:30:90); ylim(ax,[-40 20]);
xlabel(ax,'\theta [deg] (\phi = 90°)'); ylabel(ax,'Directivity [dBi]');
legend(ax,'Location','eastoutside');
saveFig(fig,outDir,'fig_p2_q3_scan');
[~,iS] = max(co);
fprintf('Q3: peak at %.0f deg, D0 = %.2f dBi, scan loss = %.2f dB\n', t(iS), max(co), max(cou)-max(co));

%% ======================= Local functions ==================================
function S = readP2(file)
    tbl = readtable(file,'VariableNamingRule','preserve');
    vn  = tbl.Properties.VariableNames;
    col = @(pat) find(contains(vn,pat,'IgnoreCase',true),1);
    S.phi   = tbl{:,col('Phi')};
    S.theta = tbl{:,col('Theta')};
    S.co    = tbl{:,col('DirL3Y')};
    S.cx    = tbl{:,col('DirL3X')};
end

function [t,co,cx] = getCut(S,phi)
    sel = abs(S.phi - phi) < 1e-6;
    [t,o] = sort(S.theta(sel));
    co = S.co(sel); co = co(o);
    cx = S.cx(sel); cx = cx(o);
end

function k = firstSideLobe(D,i0,side)
    % walk down the main lobe to the first null, then up to the next maximum
    k = i0; n = numel(D);
    while k+side >= 1 && k+side <= n && D(k+side) < D(k), k = k + side; end
    while k+side >= 1 && k+side <= n && D(k+side) >= D(k), k = k + side; end
    if k == 1 || k == n, k = []; end
end

function saveFig(fig,outDir,base)
    exportgraphics(fig,fullfile(outDir,[base '.png']),'Resolution',300);
    exportgraphics(fig,fullfile(outDir,[base '.pdf']),'ContentType','vector');
end
