clc; clear; close all;

% Step 3: Data Cleaning, Statistical Summary & Visualization

scriptDir = fileparts(mfilename('fullpath'));
if isempty(scriptDir)
    projectRoot = pwd;
else
    [~, lastFolder] = fileparts(scriptDir);
    if strcmp(lastFolder, 'src')
        projectRoot = fileparts(scriptDir);
    else
        projectRoot = scriptDir;
    end
end

candidatePaths = {
    fullfile(projectRoot, 'data', 'demand_data.csv')
    fullfile(pwd, 'data', 'demand_data.csv')
    fullfile(projectRoot, 'demand_data.csv')
    fullfile(pwd, 'demand_data.csv')
    };

csvPath = '';
for i = 1:numel(candidatePaths)
    if isfile(candidatePaths{i})
        csvPath = candidatePaths{i};
        break;
    end
end

if isempty(csvPath)
    error('demand_data.csv not found. Upload it to data/ or current folder.');
end

tbl = readtable(csvPath);
tbl.Date = datetime(tbl.Date);
tbl.Region = string(tbl.Region);

rawMissing = sum(isnan(tbl.Demand));
fprintf('Loaded %d rows from %s | Missing Demand (NaN): %d\n', height(tbl), csvPath, rawMissing);

tbl.Demand_Clean = tbl.Demand;
regions = ["R1", "R2", "R3", "R4", "R5"];
for r = 1:numel(regions)
    mask = (tbl.Region == regions(r));
    dSeries = tbl.Demand_Clean(mask);
    dClean = round(fillmissing(dSeries, 'linear', 'EndValues', 'nearest'));
    tbl.Demand_Clean(mask) = dClean;
end

if sum(isnan(tbl.Demand_Clean)) > 0
    error('Cleaned Demand still contains NaN!');
end

summaryTbl = groupsummary(tbl, 'Region', {'mean', 'median', 'std', 'min', 'max'}, 'Demand_Clean');
disp('--- Regional Demand Summary ---');
disp(summaryTbl);

resultsDir = fullfile(projectRoot, 'results');
if ~isfolder(resultsDir)
    mkdir(resultsDir);
end
writetable(tbl, fullfile(resultsDir, 'cleaned_demand_data.csv'));

fig = figure('Visible', 'off', 'Position', [100, 100, 950, 520]);
hold on;
for r = 1:numel(regions)
    subTbl = tbl(tbl.Region == regions(r), :);
    mTbl = groupsummary(subTbl, 'Date', 'month', 'mean', 'Demand_Clean');
    plot(mTbl.month_Date, mTbl.mean_Demand_Clean, '-o', 'LineWidth', 1.6, 'DisplayName', regions(r));
end
hold off;
grid on;
title('Monthly Average Cleaned Demand by Region (2025)');
xlabel('Month (1-12)');
ylabel('Average Demand (units)');
lgd = legend('Location', 'best');
title(lgd, 'Region');

saveas(fig, fullfile(resultsDir, 'demand_monthly_trend.png'));
close(fig);
fprintf('Saved cleaned_demand_data.csv and demand_monthly_trend.png to %s\n', resultsDir);
