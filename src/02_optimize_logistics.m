clc; clear; close all;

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

cleanedPath = fullfile(projectRoot, 'results', 'cleaned_demand_data.csv');
rawCandidates = {
    fullfile(projectRoot, 'data', 'demand_data.csv')
    fullfile(pwd, 'data', 'demand_data.csv')
    fullfile(projectRoot, 'demand_data.csv')
    fullfile(pwd, 'demand_data.csv')
};

regions = ["R1", "R2", "R3", "R4", "R5"];
warehouses = ["W1", "W2", "W3"];

if isfile(cleanedPath)
    tbl = readtable(cleanedPath);
    tbl.Region = string(tbl.Region);
    if ~ismember('Demand_Clean', tbl.Properties.VariableNames)
        tbl.Demand_Clean = tbl.Demand;
    end
else
    rawPath = '';
    for k = 1:numel(rawCandidates)
        if isfile(rawCandidates{k})
            rawPath = rawCandidates{k};
            break;
        end
    end
    if isempty(rawPath)
        error('No cleaned_demand_data.csv or demand_data.csv found.');
    end
    tbl = readtable(rawPath);
    tbl.Region = string(tbl.Region);
    tbl.Demand_Clean = tbl.Demand;
    for r = 1:numel(regions)
        mask = (tbl.Region == regions(r));
        tbl.Demand_Clean(mask) = round(fillmissing(tbl.Demand_Clean(mask), 'linear', 'EndValues', 'nearest'));
    end
end

numW = numel(warehouses);
numR = numel(regions);
meanDemand = zeros(1, numR);
peakDemand = zeros(1, numR);
costMat = zeros(numW, numR);

for j = 1:numR
    sub = tbl(tbl.Region == regions(j), :);
    meanDemand(j) = mean(sub.Demand_Clean);
    peakDemand(j) = max(sub.Demand_Clean);
    costMat(1, j) = sub.Cost_W1(1);
    costMat(2, j) = sub.Cost_W2(1);
    costMat(3, j) = sub.Cost_W3(1);
end

warehouseCap = [280, 260, 270];

[xMean, minCostMean] = solveTransportLP(costMat, warehouseCap, meanDemand);
[xPeak, minCostPeak] = solveTransportLP(costMat, warehouseCap, peakDemand);

fprintf('=== Mean Daily Demand Optimization ===\n');
fprintf('Total Mean Demand: %.2f | Total Capacity: %.2f | Min Cost: $%.2f\n', ...
    sum(meanDemand), sum(warehouseCap), minCostMean);
disp(array2table(round(xMean, 2), 'RowNames', warehouses, 'VariableNames', regions));

fprintf('=== Peak Daily Demand Optimization ===\n');
fprintf('Total Peak Demand: %.2f | Total Capacity: %.2f | Min Cost: $%.2f\n', ...
    sum(peakDemand), sum(warehouseCap), minCostPeak);
disp(array2table(round(xPeak, 2), 'RowNames', warehouses, 'VariableNames', regions));

resultsDir = fullfile(projectRoot, 'results');
if ~isfolder(resultsDir)
    mkdir(resultsDir);
end

outSummary = table(regions', meanDemand', peakDemand', ...
    sum(xMean, 1)', sum(xPeak, 1)', ...
    'VariableNames', {'Region', 'Mean_Demand', 'Peak_Demand', 'Shipped_Mean', 'Shipped_Peak'});
writetable(outSummary, fullfile(resultsDir, 'optimization_summary.csv'));

fig = figure('Visible', 'off', 'Position', [100, 100, 820, 460]);
imagesc(xPeak);
colorbar;
colormap(parula);
set(gca, 'XTick', 1:numR, 'XTickLabel', regions, 'YTick', 1:numW, 'YTickLabel', warehouses);
title(sprintf('Optimal Shipment Allocation at Peak Demand (Min Cost: $%.2f)', minCostPeak));
xlabel('Destination Region');
ylabel('Source Warehouse');

for i = 1:numW
    for j = 1:numR
        text(j, i, sprintf('%.0f', xPeak(i, j)), ...
            'HorizontalAlignment', 'center', 'Color', 'w', 'FontWeight', 'bold', 'FontSize', 11);
    end
end

saveas(fig, fullfile(resultsDir, 'optimal_shipment_peak.png'));
close(fig);
fprintf('Saved optimization_summary.csv and optimal_shipment_peak.png to %s\n', resultsDir);

function [xMat, totalCost] = solveTransportLP(costMat, cap, dem)
    [m, n] = size(costMat);
    if sum(cap) < sum(dem) - 1e-6
        error('Total warehouse capacity (%.2f) is less than total demand (%.2f).', sum(cap), sum(dem));
    end

    if exist('linprog', 'file') == 2
        f = costMat(:);
        A_sup = zeros(m, m*n);
        for i = 1:m
            A_sup(i, (i-1)*n + (1:n)) = 1;
        end
        A_dem = zeros(n, m*n);
        for j = 1:n
            idxCols = (0:(m-1))*n + j;
            A_dem(j, idxCols) = -1;
        end
        A = [A_sup; A_dem];
        b = [cap(:); -dem(:)];
        lb = zeros(m*n, 1);
        opts = optimoptions('linprog', 'Display', 'off');
        [xOpt, ~, exitflag] = linprog(f, A, b, [], [], lb, [], opts);
        if exitflag > 0 && ~isempty(xOpt)
            xMat = reshape(xOpt, [m, n]);
            totalCost = sum(sum(costMat .* xMat));
            return;
        end
    end

    xMat = zeros(m, n);
    remCap = cap(:)';
    remDem = dem(:)';
    while max(remDem) > 1e-6
        bestVal = inf;
        bestI = 1;
        bestJ = 1;
        for i = 1:m
            if remCap(i) <= 1e-6, continue; end
            for j = 1:n
                if remDem(j) <= 1e-6, continue; end
                if costMat(i, j) < bestVal
                    bestVal = costMat(i, j);
                    bestI = i;
                    bestJ = j;
                end
            end
        end
        ship = min(remCap(bestI), remDem(bestJ));
        xMat(bestI, bestJ) = xMat(bestI, bestJ) + ship;
        remCap(bestI) = remCap(bestI) - ship;
        remDem(bestJ) = remDem(bestJ) - ship;
    end
    totalCost = sum(sum(costMat .* xMat));
end
