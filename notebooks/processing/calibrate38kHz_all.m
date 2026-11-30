% Uses single target detection outputs from Echoview to fit the Simrad LOBE
% beam model and derive estimates of transducer gain, beamwidths, and angle
% offsets

clear; close all

%% User definitions

% Define files to process
SN = '1036';

% Define directory where files lives
fileDir = '..\CSV\SingleTarget\1036';

% Define pre-calibration transducer gain
G_old = 18.00;

% Define theoretical sphere TS (calculated using AST Sphere TS app with
% temperature, sality, and pressure from CTD at 8 m)
TS_theory = -42.39;

%% Process data

% Cycle through each serial number
for i = 1:1

    %% Read data

    % Read single target detection data
    DATA = readTargetCSV(fullfile(fileDir, '38kHz_uncalibrated.target.csv'));

    % Parse out position data
    along = DATA.Angle_minor_axis;
    athwart = DATA.Angle_major_axis;

    % Get uncompensated TS
    TS_uncomp = DATA.TS_uncomp;
    
    %% Estimate calibration parameters
    
    % Use nlinfit to find beamwidths and offset angles that best fit
    % uncompensated TS data
    options = statset('nlinfit');
    options.RobustWgtFun = 'bisquare';
    BETA0 = [-40; 17.1; 17.1; 0; 0];
    myfun = @(beta, x) beta(1) - (6.0206 .* ((2.*(x(:,1)-beta(4))./beta(2)).^2 + ...
        (2.*(x(:,2)-beta(5))./beta(3)).^2 - ...
        0.18.*(2.*(x(:,1)-beta(4))./beta(2)).^2.*(2.*(x(:,2)-beta(5))./beta(3)).^2));
    [BETA,R,J,COVB,MSE] = nlinfit([along athwart], TS_uncomp, myfun, BETA0, options);

    % Calculate beam compensation for each position based on model fit
    x = 2.*(along-BETA(4))./BETA(2);
    y = 2.*(athwart-BETA(5))./BETA(3);
    B = 6.0206 .* (x.^2 + y.^2 - 0.18.*x.^2.*y.^2);
    
    % Calculate gain by taking the mean compensated TS of on-axis pings
    % (calculation done in linear domain)
    idx = B <= 0.1;
    G_cal = G_old + ((10*log10(mean(10.^((TS_uncomp(idx)+B(idx))./10))) - TS_theory(i))/2);
    
    % Derive calibrated transducer gain
    G_cal2 = G_old + ((BETA(1) - TS_theory(i))/2);

    % Derive Equivalent Two-Way Beam Angle from beamwidths
    EBA = 10*log10(BETA(2) * BETA(3) / 5800);
    
    %% Display results
    fprintf('Serial # %s\n', SN)
    fprintf('On-axis TS = %.2f\n', BETA(1))
    fprintf('Calibrated transducer gain = %.2f\n', G_cal)
    fprintf('Alongship beamwidth = %.1f\n', BETA(2))
    fprintf('Athwartship beamwidth = %.1f\n', BETA(3))
    fprintf('Equivalent two-way beam angle = %.1f\n', EBA)
    fprintf('Alongship offset angle = %.1f\n', BETA(4))
    fprintf('Athwartship offset angle = %.1f\n', BETA(5))
    fprintf('RMS = %.2f\n', rms(R))
    fprintf('MSE = %.2f\n', MSE)
    
    % Compensate uncompensated TS by the derived calibrated gain from the
    % model fit. This is necessary to compute a Simrad-equivalent RMS
    TS = TS_uncomp - 2*(G_cal2 - G_old);
    
    % Calculate compensated TS by applying the beam compensation
    x = 2*(along-BETA(4))/BETA(2);
    y = 2*(athwart-BETA(5))/BETA(3);

    B = 6.0206 * (x.^2 + y.^2 - 0.18.*x.^2.*y.^2);
    TS_comp = TS + B;

    RMS_simrad = sqrt(mean(((TS_theory(i) - TS_comp)./2).^2));
    fprintf('RMSE = %.2f\n\n', RMS_simrad)
    
    %% Plot polar plot of detections

    % Convert positions to polar coordinates
    [TH,r] = cart2pol(athwart,along);
    
%     subplot(2,3,i)
    polarscatter(TH, r, 10, TS_comp-TS_theory(i), 'filled')
    rlim([0 10])
    title(SN)
    caxis([-1 1])
end

% subplot(2,3,6)
% set(gca, 'Visible', 'off')
h = colorbar;
% set(h, 'Position', [0.77 0.1095 .03 0.3405])
caxis([-1 1])
ylabel(h, 'TS - TS_{theory} (dB)');

saveas(gcf, ['..\FIGURES\' SN '\38kHz_polarPlot_TSdiff.png'])

function compTS = calcCompTS(BETA, X)
% Calculate compensated TS given an array of uncompensated TS and angular
% positions. Computes beam compensation using coefficients, BETA, defined
% as:
%
%   BETA(1) = Gain
%   BETA(2) = Alongship BW
%   BETA(3) = Athwarthip BW
%   BETA(4) = Alongship offset
%   BETA(5) = Athwartship offset

% Compute beam compensation
x = 2*(X(:,1)-BETA(4))/BETA(2);
y = 2*(X(:,2)-BETA(5))/BETA(3);
B = 6.0206 * (x.^2 + y.^2 - 0.18.*x.^2.*y.^2);
compTS = X(:,3) + B;

% Compensate TS by the difference between the estimated and pre-calibrated
% gains
compTS = compTS - 2*(BETA(1) - X(:,4));


end