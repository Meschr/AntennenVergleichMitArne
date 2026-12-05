T = readmatrix('Directivity_C_3D_3_95.csv');   % columns: Phi, Theta, dB(DirTotal)
phi = T(:,1); theta = T(:,2); D = T(:,3);

ph = unique(phi); th = unique(theta);
Dg = reshape(D, numel(ph), numel(th));          % rows = phi, cols = theta

figure;
imagesc(th, ph, Dg); axis xy; colorbar;
xlabel('\theta [deg]'); ylabel('\phi [deg]');
title('Directivity [dBi]');

figure; hold on; grid on;
plot(th, Dg(ph==0,:),  'DisplayName','\phi = 0°');
plot(th, Dg(ph==90,:), 'DisplayName','\phi = 90°');
xlabel('\theta [deg]'); ylabel('Directivity [dBi]'); legend;
