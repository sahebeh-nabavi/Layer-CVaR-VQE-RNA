% =========================================================================
% Layer VQE for RNA Secondary Structure Prediction
% Quantum Computing Toolbox (simulate) + Batch Benchmark Mode
%
% Features:
%   1) Single Sequence Mode OR Batch Mode (Excel/CSV dataset reading)
%   2) Detailed Layer-by-Layer Console Logging (Layer Index, Energy,
%      Best Bitstring, Max Probability, Optimizer Name & Options)
%   3) Prediction Dot-Bracket Notation Generation
%   4) Sensitivity & Specificity computation per layer vs ViennaRNA, ProbKnot, MATLAB MFE
%   5) Publication-Quality Violin Plots for each layer (Sensitivity & Specificity)
%   6) Overall Sensitivity & Specificity Violin Plots (Best Layer)
%   7) Layer-Selection Statistics (How many sequences selected each layer)
%   8) Probability distribution per layer
%   9) Professional Probability Distribution Plot
%   10) Automatic saving of all figures (.fig) & console logs (.txt)
%   11) Support for PSO, GA, Pattern Search, Simulated Annealing, Surrogate, SPSA, and COBYLA
%   12) Comprehensive Numerical Benchmark Tables (Console) +
%       Automatic CSV export for cross-algorithm comparison
% =========================================================================

clear; clc; close all;
rng(42, 'twister');

% =========================================================================
% 1. EXECUTION MODE & CONFIGURATION
% =========================================================================

% Set mode: 'single' for one sequence in code, or 'batch' for dataset file
executionMode = 'batch';   % Options: 'single' | 'batch'

% --- Single Mode Settings ---
singleRNA = 'CGGAAUCCGG';

% --- Batch Mode Settings ---
datasetFile = 'rna_benchmark_dataset2.xlsx';
% Note: If Excel is not found, a mock dataset with the sample data will be created automatically.

% --- Output / Saving Settings ---
saveFolder = fullfile(pwd, 'SavedFigures');
algorithmName = 'COBYLA'; % Optimizer name: 'PSO' | 'GA' | 'PatternSearch' | 'SimulatedAnnealing' | 'SA' | 'Surrogate' | 'SPSA' | 'COBYLA'

% --- VQE Hyperparameters ---
config.numLayers = 3;
config.maxIterPerLayer = 20;     % For PSO, GA, PatternSearch, SimulatedAnnealing, SPSA
config.numShots = 1000;
config.alpha = 0.2;
config.swarmSize = 4;            % For PSO
config.populationSize = 20;      % For GA

% Pattern Search options
config.ps.MeshTolerance = 1e-4;
config.ps.StepTolerance = 1e-4;

% Simulated Annealing options
config.sa.InitialTemperature = 100;
config.sa.ReannealInterval = 50;

% Surrogate Optimization options
config.surrogate.MaxFunctionEvaluations = 30;
config.surrogate.InitialPoints = [];  % Will be set dynamically

% SPSA (Simultaneous Perturbation Stochastic Approximation) options
config.spsa.a = 0.2;          % Initial step size parameter
config.spsa.c = 0.1;          % Initial perturbation parameter
config.spsa.alpha = 0.602;    % Step size decay exponent
config.spsa.gamma = 0.101;    % Perturbation decay exponent
config.spsa.A = 5;            % Stability constant (approx 10% of max iterations)

% COBYLA options
config.cobyla.MaxFunctionEvaluations = 200;
config.cobyla.Tolerance = 1e-6;

% Valid Watson-Crick base pairs
validPairs = ["AU","UA","CG","GC"];

% =========================================================================
% 2. START LOGGING & PREPARE DATA
% =========================================================================

if strcmpi(executionMode, 'batch')
    runName = 'Batch_Benchmark';
else
    runName = singleRNA;
end

saveAllOpenFigures(saveFolder, 'start', runName, algorithmName);

% -------- Log Optimizer Identity & Full Configuration at Start ---------
fprintf('\n############################################################\n');
fprintf('#              OPTIMIZER & CONFIGURATION REPORT             #\n');
fprintf('############################################################\n');
fprintf('Optimization Algorithm      : %s\n', upper(algorithmName));

if strcmpi(algorithmName, 'PSO')
    fprintf('MATLAB Optimizer Function   : particleswarm\n');
    fprintf('--- Optimizer Options ---\n');
    fprintf('  SwarmSize                 : %d\n', config.swarmSize);
    fprintf('  MaxIterations (per layer) : %d\n', config.maxIterPerLayer);
    fprintf('  Display                   : off (logged via OutputFcn)\n');
elseif strcmpi(algorithmName, 'GA')
    fprintf('MATLAB Optimizer Function   : ga\n');
    fprintf('--- Optimizer Options ---\n');
    fprintf('  PopulationSize            : %d\n', config.populationSize);
    fprintf('  Generations (per layer)   : %d\n', config.maxIterPerLayer);
    fprintf('  EliteCount                : %d\n', max(1, ceil(0.10*config.populationSize)));
    fprintf('  CrossoverFraction         : 0.8\n');
    fprintf('  MutationFcn               : mutationadaptfeasible\n');
    fprintf('  Display                   : iter\n');
elseif strcmpi(algorithmName, 'PatternSearch')
    fprintf('MATLAB Optimizer Function   : patternsearch\n');
    fprintf('--- Optimizer Options ---\n');
    fprintf('  MaxIterations (per layer) : %d\n', config.maxIterPerLayer);
    fprintf('  MeshTolerance             : %.2e\n', config.ps.MeshTolerance);
    fprintf('  StepTolerance             : %.2e\n', config.ps.StepTolerance);
    fprintf('  Display                   : iter\n');
elseif strcmpi(algorithmName, 'SimulatedAnnealing') || strcmpi(algorithmName, 'SA')
    fprintf('MATLAB Optimizer Function   : simulannealbnd\n');
    fprintf('--- Optimizer Options ---\n');
    fprintf('  MaxIterations (per layer) : %d\n', config.maxIterPerLayer);
    fprintf('  InitialTemperature        : %.2f\n', config.sa.InitialTemperature);
    fprintf('  ReannealInterval          : %d\n', config.sa.ReannealInterval);
    fprintf('  Display                   : iter\n');
elseif strcmpi(algorithmName, 'Surrogate')
    fprintf('MATLAB Optimizer Function   : surrogateopt\n');
    fprintf('--- Optimizer Options ---\n');
    fprintf('  MaxFunctionEvaluations    : %d\n', config.surrogate.MaxFunctionEvaluations);
    fprintf('  PlotFcn                   : optimplotfval\n');
    fprintf('  Display                   : not specified (default)\n');
elseif strcmpi(algorithmName, 'SPSA')
    fprintf('Custom SPSA Implementation   : optimizeSPSA\n');
    fprintf('--- Optimizer Options ---\n');
    fprintf('  MaxIterations (per layer) : %d\n', config.maxIterPerLayer);
    fprintf('  Initial step size (a)     : %.4f\n', config.spsa.a);
    fprintf('  Perturbation size (c)     : %.4f\n', config.spsa.c);
    fprintf('  Step decay exponent (alpha): %.4f\n', config.spsa.alpha);
    fprintf('  Perturb decay exponent (gamma): %.4f\n', config.spsa.gamma);
    fprintf('  Stability constant (A)    : %d\n', config.spsa.A);
elseif strcmpi(algorithmName, 'COBYLA')
    fprintf('MATLAB Optimizer Function   : fmincon (COBYLA via interior-point)\n');
    fprintf('--- Optimizer Options ---\n');
    fprintf('  MaxFunctionEvaluations    : %d\n', config.cobyla.MaxFunctionEvaluations);
    fprintf('  Tolerance                 : %.2e\n', config.cobyla.Tolerance);
    fprintf('  Display                   : iter\n');
    fprintf('  Algorithm                 : interior-point (COBYLA-like)\n');
end

fprintf('--- VQE Options ---\n');
fprintf('  numLayers                 : %d\n', config.numLayers);
fprintf('  numShots                  : %d\n', config.numShots);
fprintf('  alpha (CVaR fraction)     : %.2f\n', config.alpha);
fprintf('  Random Seed               : 42 (twister)\n');
fprintf('############################################################\n\n');

% Load or construct dataset table
if strcmpi(executionMode, 'batch')
    if exist(datasetFile, 'file')
        fprintf('Reading benchmark dataset from: %s\n', datasetFile);
        dataTab = readtable(datasetFile, 'VariableNamingRule', 'preserve');
    else
        fprintf('File "%s" not found. Creating sample in-memory table...\n', datasetFile);
        seqCol = {'CUACGAUAG'; 'GGGAAACCC'; 'CGGAAUCCGG'};
        viennaCol = {'.........'; '(((...)))'; '((......))'};
        matlabCol = {'.........'; '((....)).'; '((......))'};
        probknotCol = {'(((...)))'; '(((...)))'; '((......))'};

        dataTab = table(seqCol, viennaCol, matlabCol, probknotCol, ...
            'VariableNames', {'RNA_Sequence', 'ViennaRNA', 'rnafold_matlab', 'ProbKnot'});
    end
else
    % Single sequence dummy table
    dataTab = table({singleRNA}, {'N/A'}, {'N/A'}, {'N/A'}, ...
        'VariableNames', {'RNA_Sequence', 'ViennaRNA', 'rnafold_matlab', 'ProbKnot'});
end

numSamples = height(dataTab);
fprintf('Total RNA sequences to process: %d\n\n', numSamples);

% =========================================================================
% 3. PREALLOCATE METRICS FOR EACH LAYER
% =========================================================================

% Preallocate metrics arrays for benchmarking per layer
metricsPerLayer = struct();
for layer = 1:config.numLayers
    metricsPerLayer(layer).Vienna.sens = [];
    metricsPerLayer(layer).Vienna.spec = [];
    metricsPerLayer(layer).MatlabMFE.sens = [];
    metricsPerLayer(layer).MatlabMFE.spec = [];
    metricsPerLayer(layer).ProbKnot.sens = [];
    metricsPerLayer(layer).ProbKnot.spec = [];
    metricsPerLayer(layer).probabilities = [];
    metricsPerLayer(layer).energies = [];
end

% Preallocate arrays for overall metrics (best layer)
metrics.Vienna.sens = [];
metrics.Vienna.spec = [];
metrics.MatlabMFE.sens = [];
metrics.MatlabMFE.spec = [];
metrics.ProbKnot.sens = [];
metrics.ProbKnot.spec = [];
metrics.selectedProbabilities = [];

% Preallocate layer-selection statistics
layerSelectionCounts = zeros(config.numLayers + 1, 1);

% Preallocate summary results table
resultsSummary = cell(numSamples, 10);

% Store all per-layer results
allLayerResults = cell(numSamples, 1);

% =========================================================================
% 4. RUN LAYER-VQE FOR EACH RNA SEQUENCE
% =========================================================================

for s = 1:numSamples
    currentRNA = char(dataTab{s, 1});
    N = length(currentRNA);

    fprintf('\n============================================================\n');
    fprintf('PROCESSING RNA %d/%d: %s (Length: %d nt)\n', s, numSamples, currentRNA, N);
    
    if strcmpi(algorithmName, 'PSO')
        fprintf('Optimizer: %s | SwarmSize: %d | MaxIter: %d\n', ...
            upper(algorithmName), config.swarmSize, config.maxIterPerLayer);
    elseif strcmpi(algorithmName, 'GA')
        fprintf('Optimizer: %s | PopulationSize: %d | Generations: %d\n', ...
            upper(algorithmName), config.populationSize, config.maxIterPerLayer);
    elseif strcmpi(algorithmName, 'PatternSearch')
        fprintf('Optimizer: %s | MaxIter: %d | MeshTol: %.2e\n', ...
            upper(algorithmName), config.maxIterPerLayer, config.ps.MeshTolerance);
    elseif strcmpi(algorithmName, 'SimulatedAnnealing') || strcmpi(algorithmName, 'SA')
        fprintf('Optimizer: %s | MaxIter: %d | InitTemp: %.2f\n', ...
            upper(algorithmName), config.maxIterPerLayer, config.sa.InitialTemperature);
    elseif strcmpi(algorithmName, 'Surrogate')
        fprintf('Optimizer: %s | MaxEval: %d\n', ...
            upper(algorithmName), config.surrogate.MaxFunctionEvaluations);
    elseif strcmpi(algorithmName, 'SPSA')
        fprintf('Optimizer: %s | MaxIter: %d | a=%.4f | c=%.4f\n', ...
            upper(algorithmName), config.maxIterPerLayer, config.spsa.a, config.spsa.c);
    elseif strcmpi(algorithmName, 'COBYLA')
        fprintf('Optimizer: %s | MaxEval: %d | Tol: %.2e\n', ...
            upper(algorithmName), config.cobyla.MaxFunctionEvaluations, config.cobyla.Tolerance);
    end
    fprintf('============================================================\n');

    % Build allowed pairs
    allPairs = nchoosek(1:N, 2);
    allowedMask = false(size(allPairs, 1), 1);

    for q = 1:size(allPairs, 1)
        i = allPairs(q, 1);
        j = allPairs(q, 2);
        if (j - i) <= 2
            continue;
        end
        bi = currentRNA(i);
        bj = currentRNA(j);
        allowedMask(q) = isValidPair(bi, bj, validPairs);
    end

    pairs = allPairs(allowedMask, :);
    hyperParams.RNA = currentRNA;
    hyperParams.pairs = pairs;
    Q = size(pairs, 1);
    hyperParams.numQubitsConfig = Q;

    fprintf("Sequence Length N = %d | Candidate Base Pairs (Qubits) Q = %d\n", N, Q);
    printQubitMapping(pairs, currentRNA);

    if Q == 0
        fprintf("\n[Notice] No valid Watson-Crick pairs possible. Predicted structure: all-unpaired.\n");
        predictedDotBracket = repmat('.', 1, N);
        bestEnergy = 0;
        bestLayerIdx = 0;
        bestBitstring = '';
        bestProb = 0;
        layerSelectionCounts(config.numLayers + 1) = ...
            layerSelectionCounts(config.numLayers + 1) + 1;
        metrics.selectedProbabilities = [metrics.selectedProbabilities; 0];
        
        % Store dummy results for each layer
        for layer = 1:config.numLayers
            metricsPerLayer(layer).probabilities = [metricsPerLayer(layer).probabilities; 0];
        end
    else
        % Run Layer VQE with expanded logging
        vqeResults = runLayerVQE(hyperParams, validPairs, config, algorithmName, s, currentRNA);
        allLayerResults{s} = vqeResults;

        [bestEnergy, bestLayerIdx] = min(vqeResults.energies);
        bestBitstring = vqeResults.bitstrings{bestLayerIdx};
        bestProb = vqeResults.maxProbs(bestLayerIdx);

        % Store the probability of the selected quantum state
        metrics.selectedProbabilities = [metrics.selectedProbabilities; bestProb];

        % Record which layer was selected for this RNA
        layerSelectionCounts(bestLayerIdx) = layerSelectionCounts(bestLayerIdx) + 1;
        fprintf('Selected Best Layer  : Layer %d (out of %d layers)\n', bestLayerIdx, config.numLayers);
        
        % Convert bitstring to Dot-Bracket Notation
        predictedDotBracket = bitstringToDotBracket(bestBitstring, pairs, N);

        fprintf('\n------------------------------------------------------------\n');
        fprintf('>>> FINAL LAYER-VQE DECISION (RNA #%d: %s) <<<\n', s, currentRNA);
        
        if strcmpi(algorithmName, 'PSO')
            fprintf('Optimizer            : %s (SwarmSize: %d, MaxIter: %d)\n', ...
                upper(algorithmName), config.swarmSize, config.maxIterPerLayer);
        elseif strcmpi(algorithmName, 'GA')
            fprintf('Optimizer            : %s (PopulationSize: %d, Generations: %d)\n', ...
                upper(algorithmName), config.populationSize, config.maxIterPerLayer);
        elseif strcmpi(algorithmName, 'PatternSearch')
            fprintf('Optimizer            : %s (MaxIter: %d, MeshTol: %.2e)\n', ...
                upper(algorithmName), config.maxIterPerLayer, config.ps.MeshTolerance);
        elseif strcmpi(algorithmName, 'SimulatedAnnealing') || strcmpi(algorithmName, 'SA')
            fprintf('Optimizer            : %s (MaxIter: %d, InitTemp: %.2f)\n', ...
                upper(algorithmName), config.maxIterPerLayer, config.sa.InitialTemperature);
        elseif strcmpi(algorithmName, 'Surrogate')
            fprintf('Optimizer            : %s (MaxEval: %d)\n', ...
                upper(algorithmName), config.surrogate.MaxFunctionEvaluations);
        elseif strcmpi(algorithmName, 'SPSA')
            fprintf('Optimizer            : %s (MaxIter: %d, a=%.4f, c=%.4f)\n', ...
                upper(algorithmName), config.maxIterPerLayer, config.spsa.a, config.spsa.c);
        elseif strcmpi(algorithmName, 'COBYLA')
            fprintf('Optimizer            : %s (MaxEval: %d, Tol: %.2e)\n', ...
                upper(algorithmName), config.cobyla.MaxFunctionEvaluations, config.cobyla.Tolerance);
        end
        
        fprintf('Selected Best Layer  : Layer %d (out of %d layers)\n', bestLayerIdx, config.numLayers);
        fprintf('Minimum Energy       : %.4f\n', bestEnergy);
        fprintf('Selected Bitstring   : |%s> (Max Probability: %.4f / %.2f%%)\n', ...
            char(bestBitstring), bestProb, bestProb * 100);
        fprintf('Predicted Structure  : %s\n', predictedDotBracket);
        printSelectedPairs("Selected Base Pairs", bestBitstring, pairs, currentRNA);
        fprintf('------------------------------------------------------------\n');
    end

    % Get reference structures
    refVienna = char(dataTab{s, 2});
    refMatlab = char(dataTab{s, 3});
    refProbKnot = char(dataTab{s, 4});

    fprintf('\n--- BENCHMARK COMPARISON TABLE (RNA #%d) ---\n', s);
    fprintf('Sequence       : %s\n', currentRNA);
    fprintf('Layer-VQE Pred : %s  [Energy: %.4f | Layer: %d | Prob: %.4f]\n', ...
        predictedDotBracket, bestEnergy, bestLayerIdx, bestProb);
    fprintf('ViennaRNA      : %s\n', refVienna);
    fprintf('MATLAB MFE     : %s\n', refMatlab);
    fprintf('ProbKnot       : %s\n', refProbKnot);

    % Calculate Sensitivity and Specificity for each layer
    if strcmpi(executionMode, 'batch') && Q > 0
        for layer = 1:config.numLayers
            layerBitstring = vqeResults.bitstrings{layer};
            layerDotBracket = bitstringToDotBracket(layerBitstring, pairs, N);
            layerProb = vqeResults.maxProbs(layer);
            layerEnergy = vqeResults.energies(layer);
            
            % Store probabilities and energies per layer
            metricsPerLayer(layer).probabilities = [metricsPerLayer(layer).probabilities; layerProb];
            metricsPerLayer(layer).energies = [metricsPerLayer(layer).energies; layerEnergy];
            
            % Calculate metrics vs references
            [sensV, specV] = calculateSensSpec(layerDotBracket, refVienna);
            metricsPerLayer(layer).Vienna.sens = [metricsPerLayer(layer).Vienna.sens; sensV];
            metricsPerLayer(layer).Vienna.spec = [metricsPerLayer(layer).Vienna.spec; specV];
            
            [sensM, specM] = calculateSensSpec(layerDotBracket, refMatlab);
            metricsPerLayer(layer).MatlabMFE.sens = [metricsPerLayer(layer).MatlabMFE.sens; sensM];
            metricsPerLayer(layer).MatlabMFE.spec = [metricsPerLayer(layer).MatlabMFE.spec; specM];
            
            [sensP, specP] = calculateSensSpec(layerDotBracket, refProbKnot);
            metricsPerLayer(layer).ProbKnot.sens = [metricsPerLayer(layer).ProbKnot.sens; sensP];
            metricsPerLayer(layer).ProbKnot.spec = [metricsPerLayer(layer).ProbKnot.spec; specP];
        end
        
        % Store best layer metrics
        [sensV, specV] = calculateSensSpec(predictedDotBracket, refVienna);
        metrics.Vienna.sens = [metrics.Vienna.sens; sensV];
        metrics.Vienna.spec = [metrics.Vienna.spec; specV];

        [sensM, specM] = calculateSensSpec(predictedDotBracket, refMatlab);
        metrics.MatlabMFE.sens = [metrics.MatlabMFE.sens; sensM];
        metrics.MatlabMFE.spec = [metrics.MatlabMFE.spec; specM];

        [sensP, specP] = calculateSensSpec(predictedDotBracket, refProbKnot);
        metrics.ProbKnot.sens = [metrics.ProbKnot.sens; sensP];
        metrics.ProbKnot.spec = [metrics.ProbKnot.spec; specP];

        fprintf('\nAccuracy Metrics for RNA #%d:\n', s);
        fprintf('  vs ViennaRNA  -> Sensitivity: %6.3f | Specificity: %6.3f\n', sensV, specV);
        fprintf('  vs MATLAB MFE -> Sensitivity: %6.3f | Specificity: %6.3f\n', sensM, specM);
        fprintf('  vs ProbKnot   -> Sensitivity: %6.3f | Specificity: %6.3f\n', sensP, specP);

        resultsSummary{s, 1} = currentRNA;
        resultsSummary{s, 2} = predictedDotBracket;
        resultsSummary{s, 3} = sensV; resultsSummary{s, 4} = specV;
        resultsSummary{s, 5} = sensM; resultsSummary{s, 6} = specM;
        resultsSummary{s, 7} = sensP; resultsSummary{s, 8} = specP;
        resultsSummary{s, 9} = bestLayerIdx;
        resultsSummary{s, 10} = bestProb;
    end
    fprintf('\n');
end

% =========================================================================
% 5. FINAL STATISTICAL BENCHMARK SUMMARY & CONSOLE REPORT
% =========================================================================

if strcmpi(executionMode, 'batch')
    fprintf('\n=========================================================================\n');
    fprintf('                       FINAL BENCHMARK SUMMARY                           \n');
    fprintf('=========================================================================\n');
    fprintf('Optimization Algorithm : %s\n', upper(algorithmName));
    
    if strcmpi(algorithmName, 'PSO')
        fprintf('Optimizer Options      : SwarmSize = %d | MaxIterations = %d | Display = off\n', ...
            config.swarmSize, config.maxIterPerLayer);
    elseif strcmpi(algorithmName, 'GA')
        fprintf('Optimizer Options      : PopulationSize = %d | Generations = %d | EliteCount = %d\n', ...
            config.populationSize, config.maxIterPerLayer, max(1, ceil(0.10*config.populationSize)));
    elseif strcmpi(algorithmName, 'PatternSearch')
        fprintf('Optimizer Options      : MaxIterations = %d | MeshTolerance = %.2e | StepTolerance = %.2e\n', ...
            config.maxIterPerLayer, config.ps.MeshTolerance, config.ps.StepTolerance);
    elseif strcmpi(algorithmName, 'SimulatedAnnealing') || strcmpi(algorithmName, 'SA')
        fprintf('Optimizer Options      : MaxIterations = %d | InitialTemperature = %.2f | ReannealInterval = %d\n', ...
            config.maxIterPerLayer, config.sa.InitialTemperature, config.sa.ReannealInterval);
    elseif strcmpi(algorithmName, 'Surrogate')
        fprintf('Optimizer Options      : MaxFunctionEvaluations = %d\n', ...
            config.surrogate.MaxFunctionEvaluations);
    elseif strcmpi(algorithmName, 'SPSA')
        fprintf('Optimizer Options      : MaxIterations = %d | a = %.4f | c = %.4f | alpha = %.4f | gamma = %.4f | A = %d\n', ...
            config.maxIterPerLayer, config.spsa.a, config.spsa.c, config.spsa.alpha, config.spsa.gamma, config.spsa.A);
    elseif strcmpi(algorithmName, 'COBYLA')
        fprintf('Optimizer Options      : MaxFunctionEvaluations = %d | Tolerance = %.2e\n', ...
            config.cobyla.MaxFunctionEvaluations, config.cobyla.Tolerance);
    end
    
    fprintf('VQE Settings           : numLayers = %d | numShots = %d | alpha = %.2f\n', ...
        config.numLayers, config.numShots, config.alpha);
    fprintf('=========================================================================\n');

    printBenchmarkStats('ViennaRNA', metrics.Vienna.sens, metrics.Vienna.spec);
    printBenchmarkStats('MATLAB MFE', metrics.MatlabMFE.sens, metrics.MatlabMFE.spec);
    printBenchmarkStats('ProbKnot', metrics.ProbKnot.sens, metrics.ProbKnot.spec);

    % ----- Quantum State Probability Statistics -----
    fprintf('\n================ QUANTUM STATE PROBABILITY STATISTICS ================\n');
    fprintf('Statistics for selected quantum state probabilities across all sequences:\n');
    probData = metrics.selectedProbabilities;
    probDataClean = probData(~isnan(probData) & probData > 0);
    
    if ~isempty(probDataClean)
        fprintf('  Number of sequences with valid quantum states: %d\n', length(probDataClean));
        fprintf('  Mean probability     : %.4f (%.2f%%)\n', mean(probDataClean), mean(probDataClean)*100);
        fprintf('  Median probability   : %.4f (%.2f%%)\n', median(probDataClean), median(probDataClean)*100);
        fprintf('  Std deviation        : %.4f (%.2f%%)\n', std(probDataClean), std(probDataClean)*100);
        fprintf('  Min probability      : %.4f (%.2f%%)\n', min(probDataClean), min(probDataClean)*100);
        fprintf('  Max probability      : %.4f (%.2f%%)\n', max(probDataClean), max(probDataClean)*100);
        fprintf('  Q1 (25th percentile) : %.4f (%.2f%%)\n', prctile(probDataClean, 25), prctile(probDataClean, 25)*100);
        fprintf('  Q3 (75th percentile) : %.4f (%.2f%%)\n', prctile(probDataClean, 75), prctile(probDataClean, 75)*100);
    else
        fprintf('  No valid quantum state probabilities available.\n');
    end
    fprintf('=======================================================================\n\n');

    % ----- Layer Selection Statistics Across the Whole Batch -----
    fprintf('\n================ LAYER SELECTION STATISTICS (%s) ================\n', ...
        upper(algorithmName));
    fprintf('Out of %d processed sequences:\n', numSamples);
    fprintf('%-10s | %-8s | %-9s\n', 'Layer', 'Count', 'Percent');
    fprintf('-------------------------------------------\n');
    for L = 1:config.numLayers
        fprintf('Layer %-4d | %-8d | %6.1f%%\n', L, ...
            layerSelectionCounts(L), 100 * layerSelectionCounts(L) / numSamples);
    end
    fprintf('%-10s | %-8d | %6.1f%%   (sequences with no valid pairs)\n', 'NoPairs', ...
        layerSelectionCounts(config.numLayers + 1), ...
        100 * layerSelectionCounts(config.numLayers + 1) / numSamples);
    fprintf('=================================================================\n\n');

    % =========================================================================
    % 6. GENERATE VIOLIN PLOTS FOR EACH LAYER (Sensitivity & Specificity)
    % =========================================================================
    
    plotLayerSensitivityViolin(metricsPerLayer, config.numLayers, algorithmName);
    plotLayerSpecificityViolin(metricsPerLayer, config.numLayers, algorithmName);
    
    % =========================================================================
    % 7. GENERATE OVERALL VIOLIN PLOTS (Best Layer - No Layer-Wise)
    % =========================================================================
    
    plotOverallSensitivityViolin(metrics, algorithmName);
    plotOverallSpecificityViolin(metrics, algorithmName);
    
    % =========================================================================
    % 8. GENERATE PROBABILITY DISTRIBUTION PLOTS FOR EACH LAYER
    % =========================================================================
    plotLayerProbabilityDistributions(metricsPerLayer, config.numLayers, algorithmName);
    
    % =========================================================================
    % 9. GENERATE COMBINED VIOLIN PLOTS (All layers in one figure)
    % =========================================================================
    plotCombinedLayerViolinPlots(metricsPerLayer, config.numLayers, algorithmName);
    
    % =========================================================================
    % 10. GENERATE QUANTUM STATE PROBABILITY DISTRIBUTION PLOT
    % =========================================================================
    plotProfessionalProbabilityDistribution(probDataClean, algorithmName);

    % =========================================================================
    % 11. PRINT & SAVE COMPREHENSIVE NUMERICAL BENCHMARK TABLE
    % =========================================================================
    printComprehensiveBenchmarkTable(metrics, metricsPerLayer, ...
        layerSelectionCounts, config, algorithmName, numSamples);

    saveBenchmarkToCSV(metrics, metricsPerLayer, layerSelectionCounts, ...
        config, algorithmName, numSamples, saveFolder);
end

% Finish log and save figures
saveAllOpenFigures(saveFolder, 'finish', runName, algorithmName);

% =========================================================================
% FUNCTION: COMPREHENSIVE NUMERICAL BENCHMARK TABLES
% =========================================================================

function printComprehensiveBenchmarkTable(metrics, metricsPerLayer, ...
        layerSelectionCounts, config, algorithmName, numSamples)

    fprintf('\n\n');
    fprintf('########################################################################\n');
    fprintf('#          COMPREHENSIVE NUMERICAL BENCHMARK SUMMARY TABLE             #\n');
    fprintf('########################################################################\n');
    fprintf('# Optimizer : %-55s #\n', upper(algorithmName));
    fprintf('# Sequences : %-55d #\n', numSamples);
    fprintf('# Layers    : %-55d #\n', config.numLayers);
    fprintf('# Shots     : %-55d #\n', config.numShots);
    fprintf('# Alpha     : %-55.2f #\n', config.alpha);
    fprintf('########################################################################\n\n');

    % ---- TABLE 1: OVERALL PERFORMANCE (BEST LAYER) ----
    fprintf('================= TABLE 1: OVERALL PERFORMANCE (BEST LAYER) =================\n');
    fprintf('%-18s | %-9s | %-9s | %-9s | %-9s | %-9s | %-9s\n', ...
        'Reference', 'Sens Mean', 'Sens Med', 'Sens Std', ...
        'Spec Mean', 'Spec Med', 'Spec Std');
    fprintf('-------------------------------------------------------------------------------------\n');

    refNames = {'ViennaRNA', 'MATLAB MFE', 'ProbKnot'};
    refFields = {'Vienna', 'MatlabMFE', 'ProbKnot'};

    for r = 1:3
        sens = metrics.(refFields{r}).sens;
        spec = metrics.(refFields{r}).spec;
        sens = sens(~isnan(sens));
        spec = spec(~isnan(spec));

        if isempty(sens), sensStats = [NaN NaN NaN]; else
            sensStats = [mean(sens), median(sens), std(sens)];
        end
        if isempty(spec), specStats = [NaN NaN NaN]; else
            specStats = [mean(spec), median(spec), std(spec)];
        end

        fprintf('%-18s | %9.4f | %9.4f | %9.4f | %9.4f | %9.4f | %9.4f\n', ...
            refNames{r}, sensStats(1), sensStats(2), sensStats(3), ...
            specStats(1), specStats(2), specStats(3));
    end
    fprintf('=====================================================================================\n\n');

    % ---- TABLE 2: QUANTUM PROBABILITY STATISTICS ----
    fprintf('================= TABLE 2: QUANTUM STATE PROBABILITY STATISTICS =================\n');
    probData = metrics.selectedProbabilities;
    probClean = probData(~isnan(probData) & probData > 0);

    if ~isempty(probClean)
        fprintf('%-25s | %-12s\n', 'Statistic', 'Value');
        fprintf('----------------------------------------------\n');
        fprintf('%-25s | %-12d\n', 'N valid', length(probClean));
        fprintf('%-25s | %.6f (%.2f%%)\n', 'Mean Prob', mean(probClean), mean(probClean)*100);
        fprintf('%-25s | %.6f (%.2f%%)\n', 'Median Prob', median(probClean), median(probClean)*100);
        fprintf('%-25s | %.6f (%.2f%%)\n', 'Std Prob', std(probClean), std(probClean)*100);
        fprintf('%-25s | %.6f (%.2f%%)\n', 'Min Prob', min(probClean), min(probClean)*100);
        fprintf('%-25s | %.6f (%.2f%%)\n', 'Max Prob', max(probClean), max(probClean)*100);
        fprintf('%-25s | %.6f (%.2f%%)\n', 'Q1 (25%%)', prctile(probClean, 25), prctile(probClean, 25)*100);
        fprintf('%-25s | %.6f (%.2f%%)\n', 'Q3 (75%%)', prctile(probClean, 75), prctile(probClean, 75)*100);
    else
        fprintf('No valid quantum state probabilities available.\n');
    end
    fprintf('================================================================================\n\n');

    % ---- TABLE 3: PER-LAYER MEAN SENSITIVITY ----
    fprintf('================= TABLE 3: PER-LAYER MEAN SENSITIVITY =================\n');
    fprintf('%-8s | %-12s | %-12s | %-12s\n', 'Layer', 'ViennaRNA', 'MATLAB MFE', 'ProbKnot');
    fprintf('-------------------------------------------------------------\n');
    for L = 1:config.numLayers
        sV = metricsPerLayer(L).Vienna.sens;     sV = sV(~isnan(sV));
        sM = metricsPerLayer(L).MatlabMFE.sens;  sM = sM(~isnan(sM));
        sP = metricsPerLayer(L).ProbKnot.sens;   sP = sP(~isnan(sP));
        fprintf('Layer %-2d | %12.4f | %12.4f | %12.4f\n', L, ...
            safeMean(sV), safeMean(sM), safeMean(sP));
    end
    fprintf('=============================================================\n\n');

    % ---- TABLE 4: PER-LAYER MEAN SPECIFICITY ----
    fprintf('================= TABLE 4: PER-LAYER MEAN SPECIFICITY =================\n');
    fprintf('%-8s | %-12s | %-12s | %-12s\n', 'Layer', 'ViennaRNA', 'MATLAB MFE', 'ProbKnot');
    fprintf('-------------------------------------------------------------\n');
    for L = 1:config.numLayers
        sV = metricsPerLayer(L).Vienna.spec;     sV = sV(~isnan(sV));
        sM = metricsPerLayer(L).MatlabMFE.spec;  sM = sM(~isnan(sM));
        sP = metricsPerLayer(L).ProbKnot.spec;   sP = sP(~isnan(sP));
        fprintf('Layer %-2d | %12.4f | %12.4f | %12.4f\n', L, ...
            safeMean(sV), safeMean(sM), safeMean(sP));
    end
    fprintf('=============================================================\n\n');

    % ---- TABLE 5: PER-LAYER MEAN PROBABILITY ----
    fprintf('================= TABLE 5: PER-LAYER MEAN QUANTUM PROBABILITY =================\n');
    fprintf('%-8s | %-15s | %-15s | %-15s\n', 'Layer', 'Mean Prob', 'Median Prob', 'Max Prob');
    fprintf('-------------------------------------------------------------------\n');
    for L = 1:config.numLayers
        p = metricsPerLayer(L).probabilities;
        p = p(~isnan(p) & p > 0);
        if isempty(p)
            fprintf('Layer %-2d | %15s | %15s | %15s\n', L, 'N/A', 'N/A', 'N/A');
        else
            fprintf('Layer %-2d | %15.6f | %15.6f | %15.6f\n', L, ...
                mean(p), median(p), max(p));
        end
    end
    fprintf('===================================================================\n\n');

    % ---- TABLE 6: LAYER SELECTION STATISTICS ----
    fprintf('================= TABLE 6: LAYER SELECTION STATISTICS =================\n');
    fprintf('%-10s | %-8s | %-10s\n', 'Layer', 'Count', 'Percent');
    fprintf('---------------------------------------\n');
    for L = 1:config.numLayers
        fprintf('Layer %-4d | %-8d | %7.2f%%\n', L, ...
            layerSelectionCounts(L), ...
            100 * layerSelectionCounts(L) / numSamples);
    end
    fprintf('%-10s | %-8d | %7.2f%%\n', 'NoPairs', ...
        layerSelectionCounts(config.numLayers + 1), ...
        100 * layerSelectionCounts(config.numLayers + 1) / numSamples);
    fprintf('=======================================================\n\n');

    % ---- TABLE 7: SINGLE-LINE SUMMARY FOR CROSS-ALGORITHM COMPARISON ----
    fprintf('================= TABLE 7: SINGLE-LINE SUMMARY (COPY TO EXCEL) =================\n');
    fprintf('%-10s | %-9s | %-9s | %-9s | %-9s | %-9s | %-9s | %-9s | %-9s | %-9s\n', ...
        'Algorithm', 'V-Sens', 'V-Spec', 'M-Sens', 'M-Spec', 'P-Sens', 'P-Spec', ...
        'Prob-Mean', 'Prob-Max', 'BestLayer%');
    fprintf('---------------------------------------------------------------------------------------------------\n');

    vSens = safeMean(metrics.Vienna.sens(~isnan(metrics.Vienna.sens)));
    vSpec = safeMean(metrics.Vienna.spec(~isnan(metrics.Vienna.spec)));
    mSens = safeMean(metrics.MatlabMFE.sens(~isnan(metrics.MatlabMFE.sens)));
    mSpec = safeMean(metrics.MatlabMFE.spec(~isnan(metrics.MatlabMFE.spec)));
    pSens = safeMean(metrics.ProbKnot.sens(~isnan(metrics.ProbKnot.sens)));
    pSpec = safeMean(metrics.ProbKnot.spec(~isnan(metrics.ProbKnot.spec)));

    if isempty(probClean)
        pMean = NaN; pMax = NaN;
    else
        pMean = mean(probClean); pMax = max(probClean);
    end

    [~, bestL] = max(layerSelectionCounts(1:config.numLayers));
    bestLPercent = 100 * layerSelectionCounts(bestL) / numSamples;

    fprintf('%-10s | %9.4f | %9.4f | %9.4f | %9.4f | %9.4f | %9.4f | %9.4f | %9.4f | %8.2f%%\n', ...
        upper(algorithmName), vSens, vSpec, mSens, mSpec, pSens, pSpec, pMean, pMax, bestLPercent);
    fprintf('===================================================================================================\n\n');
end

% =========================================================================
% FUNCTION: SAVE BENCHMARK RESULTS TO CSV (cross-algorithm)
% =========================================================================

function saveBenchmarkToCSV(metrics, metricsPerLayer, layerSelectionCounts, ...
        config, algorithmName, numSamples, saveFolder)

    if ~exist(saveFolder, 'dir'), mkdir(saveFolder); end

    csvFile = fullfile(saveFolder, 'Benchmark_Summary_AllAlgorithms.csv');

    probData = metrics.selectedProbabilities;
    probClean = probData(~isnan(probData) & probData > 0);
    if isempty(probClean)
        pMean = NaN; pMed = NaN; pMax = NaN; pMin = NaN;
    else
        pMean = mean(probClean); pMed = median(probClean);
        pMax = max(probClean);  pMin = min(probClean);
    end

    [~, bestL] = max(layerSelectionCounts(1:config.numLayers));
    bestLPercent = 100 * layerSelectionCounts(bestL) / numSamples;

    layerSensV = zeros(1, config.numLayers);
    layerSensM = zeros(1, config.numLayers);
    layerSensP = zeros(1, config.numLayers);
    layerSpecV = zeros(1, config.numLayers);
    layerSpecM = zeros(1, config.numLayers);
    layerSpecP = zeros(1, config.numLayers);
    layerProb  = zeros(1, config.numLayers);
    layerSelPct = zeros(1, config.numLayers);

    for L = 1:config.numLayers
        layerSensV(L) = safeMean(metricsPerLayer(L).Vienna.sens(~isnan(metricsPerLayer(L).Vienna.sens)));
        layerSensM(L) = safeMean(metricsPerLayer(L).MatlabMFE.sens(~isnan(metricsPerLayer(L).MatlabMFE.sens)));
        layerSensP(L) = safeMean(metricsPerLayer(L).ProbKnot.sens(~isnan(metricsPerLayer(L).ProbKnot.sens)));
        layerSpecV(L) = safeMean(metricsPerLayer(L).Vienna.spec(~isnan(metricsPerLayer(L).Vienna.spec)));
        layerSpecM(L) = safeMean(metricsPerLayer(L).MatlabMFE.spec(~isnan(metricsPerLayer(L).MatlabMFE.spec)));
        layerSpecP(L) = safeMean(metricsPerLayer(L).ProbKnot.spec(~isnan(metricsPerLayer(L).ProbKnot.spec)));

        pp = metricsPerLayer(L).probabilities;
        pp = pp(~isnan(pp) & pp > 0);
        if isempty(pp), layerProb(L) = NaN; else, layerProb(L) = mean(pp); end

        layerSelPct(L) = 100 * layerSelectionCounts(L) / numSamples;
    end

    header = {'Algorithm', ...
        'Vienna_Sens_Mean','Vienna_Sens_Median','Vienna_Sens_Std', ...
        'Vienna_Spec_Mean','Vienna_Spec_Median','Vienna_Spec_Std', ...
        'Matlab_Sens_Mean','Matlab_Sens_Median','Matlab_Sens_Std', ...
        'Matlab_Spec_Mean','Matlab_Spec_Median','Matlab_Spec_Std', ...
        'ProbKnot_Sens_Mean','ProbKnot_Sens_Median','ProbKnot_Sens_Std', ...
        'ProbKnot_Spec_Mean','ProbKnot_Spec_Median','ProbKnot_Spec_Std', ...
        'Prob_Mean','Prob_Median','Prob_Max','Prob_Min', ...
        'BestLayer','BestLayer_Percent','NumSequences','NumLayers'};

    for L = 1:config.numLayers, header{end+1} = sprintf('Layer%d_Sens_Vienna', L); end %#ok<AGROW>
    for L = 1:config.numLayers, header{end+1} = sprintf('Layer%d_Sens_Matlab', L); end %#ok<AGROW>
    for L = 1:config.numLayers, header{end+1} = sprintf('Layer%d_Sens_ProbKnot', L); end %#ok<AGROW>
    for L = 1:config.numLayers, header{end+1} = sprintf('Layer%d_Spec_Vienna', L); end %#ok<AGROW>
    for L = 1:config.numLayers, header{end+1} = sprintf('Layer%d_Spec_Matlab', L); end %#ok<AGROW>
    for L = 1:config.numLayers, header{end+1} = sprintf('Layer%d_Spec_ProbKnot', L); end %#ok<AGROW>
    for L = 1:config.numLayers, header{end+1} = sprintf('Layer%d_Prob_Mean', L); end %#ok<AGROW>
    for L = 1:config.numLayers, header{end+1} = sprintf('Layer%d_SelectedPercent', L); end %#ok<AGROW>

    row = {upper(algorithmName), ...
        safeMean(metrics.Vienna.sens), safeMedian(metrics.Vienna.sens), safeStd(metrics.Vienna.sens), ...
        safeMean(metrics.Vienna.spec), safeMedian(metrics.Vienna.spec), safeStd(metrics.Vienna.spec), ...
        safeMean(metrics.MatlabMFE.sens), safeMedian(metrics.MatlabMFE.sens), safeStd(metrics.MatlabMFE.sens), ...
        safeMean(metrics.MatlabMFE.spec), safeMedian(metrics.MatlabMFE.spec), safeStd(metrics.MatlabMFE.spec), ...
        safeMean(metrics.ProbKnot.sens), safeMedian(metrics.ProbKnot.sens), safeStd(metrics.ProbKnot.sens), ...
        safeMean(metrics.ProbKnot.spec), safeMedian(metrics.ProbKnot.spec), safeStd(metrics.ProbKnot.spec), ...
        pMean, pMed, pMax, pMin, ...
        bestL, bestLPercent, numSamples, config.numLayers};

    row = [row, num2cell(layerSensV), num2cell(layerSensM), num2cell(layerSensP), ...
                num2cell(layerSpecV), num2cell(layerSpecM), num2cell(layerSpecP), ...
                num2cell(layerProb),  num2cell(layerSelPct)];

    if exist(csvFile, 'file')
        fid = fopen(csvFile, 'r');
        firstLine = fgetl(fid);
        fclose(fid);
        writeHeader = isempty(strfind(firstLine, 'Algorithm')); %#ok<STREMP>
    else
        writeHeader = true;
    end

    fid = fopen(csvFile, 'a');
    if writeHeader
        for c = 1:length(header)-1
            fprintf(fid, '%s,', header{c});
        end
        fprintf(fid, '%s\n', header{end});
    end
    for c = 1:length(row)-1
        writeCellValue(fid, row{c});
        fprintf(fid, ',');
    end
    writeCellValue(fid, row{end});
    fprintf(fid, '\n');
    fclose(fid);

    fprintf('\n[CSV] Benchmark summary saved/appended to:\n  %s\n', csvFile);
end

function writeCellValue(fid, val)
    if ischar(val) || isstring(val)
        fprintf(fid, '%s', char(val));
    elseif isnumeric(val)
        if isnan(val)
            fprintf(fid, 'NaN');
        else
            fprintf(fid, '%.6f', val);
        end
    else
        fprintf(fid, '%s', char(string(val)));
    end
end

function m = safeMean(x)
    x = x(~isnan(x));
    if isempty(x), m = NaN; else, m = mean(x); end
end

function m = safeMedian(x)
    x = x(~isnan(x));
    if isempty(x), m = NaN; else, m = median(x); end
end

function s = safeStd(x)
    x = x(~isnan(x));
    if numel(x) < 2, s = NaN; else, s = std(x); end
end

% =========================================================================
% FUNCTION: PLOT OVERALL SENSITIVITY VIOLIN PLOT (Best Layer)
% =========================================================================

function plotOverallSensitivityViolin(metrics, algorithmName)
    
    viennaSensClean = metrics.Vienna.sens(~isnan(metrics.Vienna.sens));
    matlabSensClean = metrics.MatlabMFE.sens(~isnan(metrics.MatlabMFE.sens));
    probknotSensClean = metrics.ProbKnot.sens(~isnan(metrics.ProbKnot.sens));
    
    if isempty(viennaSensClean) || isempty(matlabSensClean) || isempty(probknotSensClean)
        fprintf('Warning: Insufficient data for Overall Sensitivity Violin Plot\n');
        return;
    end
    
    data = {viennaSensClean, matlabSensClean, probknotSensClean};
    labels = {'ViennaRNA', 'MATLAB MFE', 'ProbKnot'};
    positions = [1, 2, 3];
    
    methodColors = [
        0.90, 0.40, 0.20;
        0.20, 0.50, 0.80;
        0.10, 0.70, 0.40
    ];
    
    fig = figure('Name', ['Overall Sensitivity - ' upper(algorithmName)], ...
        'Color', 'w', 'Position', [150, 150, 750, 580]);
    
    ax = axes('Parent', fig, ...
        'FontName', 'Times New Roman', ...
        'FontSize', 13, ...
        'LineWidth', 1.8, ...
        'TickDir', 'out', ...
        'Box', 'off');
    hold(ax, 'on');
    
    maxWidth = 0.38;
    
    violinHandles = [];
    meanHandles = [];
    
    for i = 1:numel(data)
        x = data{i};
        ygrid = linspace(0, 1, 300);
        
        if numel(x) > 2 && var(x) > 1e-6
            bw = 0.08 * (std(x) / 0.5);
            [f, yi] = ksdensity(x, ygrid, 'Bandwidth', max(0.02, bw));
            f = f ./ max(f) * maxWidth;
        else
            f = zeros(size(ygrid));
            if ~isempty(x)
                idx = max(1, min(round(mean(x)*299)+1, length(ygrid)));
                f(idx) = maxWidth;
            end
            yi = ygrid;
        end
        
        xv = [positions(i) + f, fliplr(positions(i) - f)];
        yv = [yi, fliplr(yi)];
        
        h = patch(xv, yv, methodColors(i, :), ...
            'FaceAlpha', 0.45, ...
            'EdgeColor', methodColors(i, :), ...
            'LineWidth', 1.8);
        violinHandles = [violinHandles, h];
        
        q1 = prctile(x, 25);
        q3 = prctile(x, 75);
        plot([positions(i), positions(i)], [q1, q3], ...
            '-', 'Color', [0.1, 0.1, 0.1], 'LineWidth', 3.5);
        
        medVal = median(x);
        scatter(positions(i), medVal, 120, 'k', 'filled', ...
            'MarkerFaceColor', [0, 0, 0], ...
            'MarkerEdgeColor', 'w', 'LineWidth', 1.5, ...
            'Marker', 'd');
        
        meanVal = mean(x);
        meanHandle = scatter(positions(i), meanVal, 140, 'd', ...
            'MarkerFaceColor', [0.95, 0.85, 0.15], ...
            'MarkerEdgeColor', [0.3, 0.3, 0.3], ...
            'LineWidth', 2.0);
        meanHandles = [meanHandles, meanHandle];
        
        rng(10 + i);
        jitter = (rand(size(x)) - 0.5) * 0.14;
        scatter(positions(i) + jitter, x, 45, ...
            'MarkerFaceColor', methodColors(i, :), ...
            'MarkerEdgeColor', 'w', ...
            'LineWidth', 0.8, ...
            'MarkerFaceAlpha', 0.45);
    end
    
    xlim([0.4, 3.6]);
    ylim([-0.03, 1.03]);
    
    set(gca, ...
        'XTick', positions, ...
        'XTickLabel', labels, ...
        'YTick', 0:0.2:1, ...
        'YTickLabel', {'0.0', '0.2', '0.4', '0.6', '0.8', '1.0'});
    
    ylabel('Sensitivity', ...
        'FontName', 'Times New Roman', ...
        'FontSize', 16, ...
        'FontWeight', 'bold');
    
    title(['Sensitivity Comparison - ' upper(algorithmName)], ...
        'FontName', 'Times New Roman', ...
        'FontSize', 16, ...
        'FontWeight', 'bold');
    
    legendHandles = [violinHandles, meanHandles(1)];
    legendLabels = {'Distribution', 'Mean'};
    legend(legendHandles, legendLabels, ...
        'Location', 'southoutside', ...
        'Orientation', 'horizontal', ...
        'Box', 'off', ...
        'FontName', 'Times New Roman', ...
        'FontSize', 12, ...
        'NumColumns', 2);
    
    grid off;
    box off;
    
    yline(0.5, '--', 'Color', [0.6, 0.6, 0.6], 'LineWidth', 1, 'HandleVisibility', 'off');
    
    hold off;
    
    saveFolder = fullfile(pwd, 'SavedFigures');
    if ~exist(saveFolder, 'dir'), mkdir(saveFolder); end
    
    savefig(fig, fullfile(saveFolder, ['Overall_Sensitivity_' upper(algorithmName) '.fig']));
    print(fig, fullfile(saveFolder, ['Overall_Sensitivity_' upper(algorithmName) '.png']), '-dpng', '-r600');
end

% =========================================================================
% FUNCTION: PLOT OVERALL SPECIFICITY VIOLIN PLOT (Best Layer)
% =========================================================================

function plotOverallSpecificityViolin(metrics, algorithmName)
    
    viennaSpecClean = metrics.Vienna.spec(~isnan(metrics.Vienna.spec));
    matlabSpecClean = metrics.MatlabMFE.spec(~isnan(metrics.MatlabMFE.spec));
    probknotSpecClean = metrics.ProbKnot.spec(~isnan(metrics.ProbKnot.spec));
    
    if isempty(viennaSpecClean) || isempty(matlabSpecClean) || isempty(probknotSpecClean)
        fprintf('Warning: Insufficient data for Overall Specificity Violin Plot\n');
        return;
    end
    
    data = {viennaSpecClean, matlabSpecClean, probknotSpecClean};
    labels = {'ViennaRNA', 'MATLAB MFE', 'ProbKnot'};
    positions = [1, 2, 3];
    
    methodColors = [
        0.90, 0.40, 0.20;
        0.20, 0.50, 0.80;
        0.10, 0.70, 0.40
    ];
    
    fig = figure('Name', ['Overall Specificity - ' upper(algorithmName)], ...
        'Color', 'w', 'Position', [150, 150, 750, 580]);
    
    ax = axes('Parent', fig, ...
        'FontName', 'Times New Roman', ...
        'FontSize', 13, ...
        'LineWidth', 1.8, ...
        'TickDir', 'out', ...
        'Box', 'off');
    hold(ax, 'on');
    
    maxWidth = 0.38;
    
    violinHandles = [];
    meanHandles = [];
    
    for i = 1:numel(data)
        x = data{i};
        ygrid = linspace(0, 1, 300);
        
        if numel(x) > 2 && var(x) > 1e-6
            bw = 0.08 * (std(x) / 0.5);
            [f, yi] = ksdensity(x, ygrid, 'Bandwidth', max(0.02, bw));
            f = f ./ max(f) * maxWidth;
        else
            f = zeros(size(ygrid));
            if ~isempty(x)
                idx = max(1, min(round(mean(x)*299)+1, length(ygrid)));
                f(idx) = maxWidth;
            end
            yi = ygrid;
        end
        
        xv = [positions(i) + f, fliplr(positions(i) - f)];
        yv = [yi, fliplr(yi)];
        
        h = patch(xv, yv, methodColors(i, :), ...
            'FaceAlpha', 0.45, ...
            'EdgeColor', methodColors(i, :), ...
            'LineWidth', 1.8);
        violinHandles = [violinHandles, h];
        
        q1 = prctile(x, 25);
        q3 = prctile(x, 75);
        plot([positions(i), positions(i)], [q1, q3], ...
            '-', 'Color', [0.1, 0.1, 0.1], 'LineWidth', 3.5);
        
        medVal = median(x);
        scatter(positions(i), medVal, 120, 'k', 'filled', ...
            'MarkerFaceColor', [0, 0, 0], ...
            'MarkerEdgeColor', 'w', 'LineWidth', 1.5, ...
            'Marker', 'd');
        
        meanVal = mean(x);
        meanHandle = scatter(positions(i), meanVal, 140, 'd', ...
            'MarkerFaceColor', [0.95, 0.85, 0.15], ...
            'MarkerEdgeColor', [0.3, 0.3, 0.3], ...
            'LineWidth', 2.0);
        meanHandles = [meanHandles, meanHandle];
        
        rng(20 + i);
        jitter = (rand(size(x)) - 0.5) * 0.14;
        scatter(positions(i) + jitter, x, 45, ...
            'MarkerFaceColor', methodColors(i, :), ...
            'MarkerEdgeColor', 'w', ...
            'LineWidth', 0.8, ...
            'MarkerFaceAlpha', 0.45);
    end
    
    xlim([0.4, 3.6]);
    ylim([-0.03, 1.03]);
    
    set(gca, ...
        'XTick', positions, ...
        'XTickLabel', labels, ...
        'YTick', 0:0.2:1, ...
        'YTickLabel', {'0.0', '0.2', '0.4', '0.6', '0.8', '1.0'});
    
    ylabel('Specificity', ...
        'FontName', 'Times New Roman', ...
        'FontSize', 16, ...
        'FontWeight', 'bold');
    
    title(['Specificity Comparison - ' upper(algorithmName)], ...
        'FontName', 'Times New Roman', ...
        'FontSize', 16, ...
        'FontWeight', 'bold');
    
    legendHandles = [violinHandles, meanHandles(1)];
    legendLabels = {'Distribution', 'Mean'};
    legend(legendHandles, legendLabels, ...
        'Location', 'southoutside', ...
        'Orientation', 'horizontal', ...
        'Box', 'off', ...
        'FontName', 'Times New Roman', ...
        'FontSize', 12, ...
        'NumColumns', 2);
    
    grid off;
    box off;
    
    yline(0.5, '--', 'Color', [0.6, 0.6, 0.6], 'LineWidth', 1, 'HandleVisibility', 'off');
    
    hold off;
    
    saveFolder = fullfile(pwd, 'SavedFigures');
    if ~exist(saveFolder, 'dir'), mkdir(saveFolder); end
    
    savefig(fig, fullfile(saveFolder, ['Overall_Specificity_' upper(algorithmName) '.fig']));
    print(fig, fullfile(saveFolder, ['Overall_Specificity_' upper(algorithmName) '.png']), '-dpng', '-r600');
end

% =========================================================================
% FUNCTION: PLOT SENSITIVITY VIOLIN PLOTS FOR EACH LAYER
% =========================================================================

function plotLayerSensitivityViolin(metricsPerLayer, numLayers, algorithmName)
    
    fig = figure('Name', ['Layer-wise Sensitivity - ' upper(algorithmName)], ...
        'Color', 'w', 'Position', [100, 100, 1200, 800]);
    
    methodColors = [
        0.90, 0.40, 0.20;
        0.20, 0.50, 0.80;
        0.10, 0.70, 0.40
    ];
    
    methodNames = {'ViennaRNA', 'MATLAB MFE', 'ProbKnot'};
    
    for layer = 1:numLayers
        subplot(1, numLayers, layer);
        
        data = {};
        validMethods = [];
        
        if isfield(metricsPerLayer(layer), 'Vienna') && isfield(metricsPerLayer(layer).Vienna, 'sens')
            d1 = metricsPerLayer(layer).Vienna.sens(~isnan(metricsPerLayer(layer).Vienna.sens));
            if ~isempty(d1)
                data{end+1} = d1; %#ok<AGROW>
                validMethods = [validMethods, 1]; %#ok<AGROW>
            end
        end
        
        if isfield(metricsPerLayer(layer), 'MatlabMFE') && isfield(metricsPerLayer(layer).MatlabMFE, 'sens')
            d2 = metricsPerLayer(layer).MatlabMFE.sens(~isnan(metricsPerLayer(layer).MatlabMFE.sens));
            if ~isempty(d2)
                data{end+1} = d2; %#ok<AGROW>
                validMethods = [validMethods, 2]; %#ok<AGROW>
            end
        end
        
        if isfield(metricsPerLayer(layer), 'ProbKnot') && isfield(metricsPerLayer(layer).ProbKnot, 'sens')
            d3 = metricsPerLayer(layer).ProbKnot.sens(~isnan(metricsPerLayer(layer).ProbKnot.sens));
            if ~isempty(d3)
                data{end+1} = d3; %#ok<AGROW>
                validMethods = [validMethods, 3]; %#ok<AGROW>
            end
        end
        
        if isempty(data)
            text(0.5, 0.5, 'No Data Available', ...
                'HorizontalAlignment', 'center', 'FontSize', 12);
            title(['Layer ' num2str(layer)], 'FontSize', 13, 'FontWeight', 'bold');
            continue;
        end
        
        positions = 1:length(data);
        labels = methodNames(validMethods);
        
        hold on;
        maxWidth = 0.35;
        
        for i = 1:length(data)
            x = data{i};
            ygrid = linspace(0, 1, 300);
            
            if numel(x) > 2 && var(x) > 1e-6
                bw = 0.08 * (std(x) / 0.5);
                [f, yi] = ksdensity(x, ygrid, 'Bandwidth', max(0.02, bw));
                f = f ./ max(f) * maxWidth;
            else
                f = zeros(size(ygrid));
                if ~isempty(x)
                    idx = max(1, min(round(mean(x)*299)+1, length(ygrid)));
                    f(idx) = maxWidth;
                end
                yi = ygrid;
            end
            
            xv = [positions(i) + f, fliplr(positions(i) - f)];
            yv = [yi, fliplr(yi)];
            
            patch(xv, yv, methodColors(validMethods(i), :), ...
                'FaceAlpha', 0.45, ...
                'EdgeColor', methodColors(validMethods(i), :), ...
                'LineWidth', 1.5);
            
            q1 = prctile(x, 25);
            q3 = prctile(x, 75);
            plot([positions(i), positions(i)], [q1, q3], ...
                '-', 'Color', [0.1, 0.1, 0.1], 'LineWidth', 3);
            
            medVal = median(x);
            scatter(positions(i), medVal, 80, 'k', 'filled', ...
                'MarkerFaceColor', [0, 0, 0], ...
                'MarkerEdgeColor', 'w', 'LineWidth', 1);
            
            meanVal = mean(x);
            scatter(positions(i), meanVal, 100, 'd', ...
                'MarkerFaceColor', [0.95, 0.85, 0.15], ...
                'MarkerEdgeColor', [0.3, 0.3, 0.3], 'LineWidth', 1.5);
            
            rng(10 + layer + i);
            jitter = (rand(size(x)) - 0.5) * 0.12;
            scatter(positions(i) + jitter, x, 35, ...
                'MarkerFaceColor', methodColors(validMethods(i), :), ...
                'MarkerEdgeColor', 'w', 'LineWidth', 0.5, ...
                'MarkerFaceAlpha', 0.4);
        end
        
        xlim([0.5, length(data)+0.5]);
        ylim([-0.05, 1.05]);
        
        set(gca, 'XTick', positions, 'XTickLabel', labels, ...
            'FontName', 'Times New Roman', 'FontSize', 11, ...
            'TickDir', 'out', 'Box', 'off');
        
        if layer == 1
            ylabel('Sensitivity', 'FontName', 'Times New Roman', ...
                'FontSize', 14, 'FontWeight', 'bold');
        end
        
        title(['Layer ' num2str(layer)], 'FontName', 'Times New Roman', ...
            'FontSize', 13, 'FontWeight', 'bold');
        
        grid off;
        box off;
        
        yline(0.5, '--', 'Color', [0.6, 0.6, 0.6], 'LineWidth', 0.8, 'HandleVisibility', 'off');
        
        hold off;
    end
    
    sgtitle(['Layer-wise Sensitivity Comparison - ' upper(algorithmName)], ...
        'FontName', 'Times New Roman', 'FontSize', 16, 'FontWeight', 'bold');
    
    saveFolder = fullfile(pwd, 'SavedFigures');
    if ~exist(saveFolder, 'dir'), mkdir(saveFolder); end
    
    savefig(fig, fullfile(saveFolder, ['Layer_Sensitivity_' upper(algorithmName) '.fig']));
    print(fig, fullfile(saveFolder, ['Layer_Sensitivity_' upper(algorithmName) '.png']), '-dpng', '-r600');
end

% =========================================================================
% FUNCTION: PLOT SPECIFICITY VIOLIN PLOTS FOR EACH LAYER
% =========================================================================

function plotLayerSpecificityViolin(metricsPerLayer, numLayers, algorithmName)
    
    fig = figure('Name', ['Layer-wise Specificity - ' upper(algorithmName)], ...
        'Color', 'w', 'Position', [100, 100, 1200, 800]);
    
    methodColors = [
        0.90, 0.40, 0.20;
        0.20, 0.50, 0.80;
        0.10, 0.70, 0.40
    ];
    
    methodNames = {'ViennaRNA', 'MATLAB MFE', 'ProbKnot'};
    
    for layer = 1:numLayers
        subplot(1, numLayers, layer);
        
        data = {};
        validMethods = [];
        
        if isfield(metricsPerLayer(layer), 'Vienna') && isfield(metricsPerLayer(layer).Vienna, 'spec')
            d1 = metricsPerLayer(layer).Vienna.spec(~isnan(metricsPerLayer(layer).Vienna.spec));
            if ~isempty(d1)
                data{end+1} = d1; %#ok<AGROW>
                validMethods = [validMethods, 1]; %#ok<AGROW>
            end
        end
        
        if isfield(metricsPerLayer(layer), 'MatlabMFE') && isfield(metricsPerLayer(layer).MatlabMFE, 'spec')
            d2 = metricsPerLayer(layer).MatlabMFE.spec(~isnan(metricsPerLayer(layer).MatlabMFE.spec));
            if ~isempty(d2)
                data{end+1} = d2; %#ok<AGROW>
                validMethods = [validMethods, 2]; %#ok<AGROW>
            end
        end
        
        if isfield(metricsPerLayer(layer), 'ProbKnot') && isfield(metricsPerLayer(layer).ProbKnot, 'spec')
            d3 = metricsPerLayer(layer).ProbKnot.spec(~isnan(metricsPerLayer(layer).ProbKnot.spec));
            if ~isempty(d3)
                data{end+1} = d3; %#ok<AGROW>
                validMethods = [validMethods, 3]; %#ok<AGROW>
            end
        end
        
        if isempty(data)
            text(0.5, 0.5, 'No Data Available', ...
                'HorizontalAlignment', 'center', 'FontSize', 12);
            title(['Layer ' num2str(layer)], 'FontSize', 13, 'FontWeight', 'bold');
            continue;
        end
        
        positions = 1:length(data);
        labels = methodNames(validMethods);
        
        hold on;
        maxWidth = 0.35;
        
        for i = 1:length(data)
            x = data{i};
            ygrid = linspace(0, 1, 300);
            
            if numel(x) > 2 && var(x) > 1e-6
                bw = 0.08 * (std(x) / 0.5);
                [f, yi] = ksdensity(x, ygrid, 'Bandwidth', max(0.02, bw));
                f = f ./ max(f) * maxWidth;
            else
                f = zeros(size(ygrid));
                if ~isempty(x)
                    idx = max(1, min(round(mean(x)*299)+1, length(ygrid)));
                    f(idx) = maxWidth;
                end
                yi = ygrid;
            end
            
            xv = [positions(i) + f, fliplr(positions(i) - f)];
            yv = [yi, fliplr(yi)];
            
            patch(xv, yv, methodColors(validMethods(i), :), ...
                'FaceAlpha', 0.45, ...
                'EdgeColor', methodColors(validMethods(i), :), ...
                'LineWidth', 1.5);
            
            q1 = prctile(x, 25);
            q3 = prctile(x, 75);
            plot([positions(i), positions(i)], [q1, q3], ...
                '-', 'Color', [0.1, 0.1, 0.1], 'LineWidth', 3);
            
            medVal = median(x);
            scatter(positions(i), medVal, 80, 'k', 'filled', ...
                'MarkerFaceColor', [0, 0, 0], ...
                'MarkerEdgeColor', 'w', 'LineWidth', 1);
            
            meanVal = mean(x);
            scatter(positions(i), meanVal, 100, 'd', ...
                'MarkerFaceColor', [0.95, 0.85, 0.15], ...
                'MarkerEdgeColor', [0.3, 0.3, 0.3], 'LineWidth', 1.5);
            
            rng(20 + layer + i);
            jitter = (rand(size(x)) - 0.5) * 0.12;
            scatter(positions(i) + jitter, x, 35, ...
                'MarkerFaceColor', methodColors(validMethods(i), :), ...
                'MarkerEdgeColor', 'w', 'LineWidth', 0.5, ...
                'MarkerFaceAlpha', 0.4);
        end
        
        xlim([0.5, length(data)+0.5]);
        ylim([-0.05, 1.05]);
        
        set(gca, 'XTick', positions, 'XTickLabel', labels, ...
            'FontName', 'Times New Roman', 'FontSize', 11, ...
            'TickDir', 'out', 'Box', 'off');
        
        if layer == 1
            ylabel('Specificity', 'FontName', 'Times New Roman', ...
                'FontSize', 14, 'FontWeight', 'bold');
        end
        
        title(['Layer ' num2str(layer)], 'FontName', 'Times New Roman', ...
            'FontSize', 13, 'FontWeight', 'bold');
        
        grid off;
        box off;
        
        yline(0.5, '--', 'Color', [0.6, 0.6, 0.6], 'LineWidth', 0.8, 'HandleVisibility', 'off');
        
        hold off;
    end
    
    sgtitle(['Layer-wise Specificity Comparison - ' upper(algorithmName)], ...
        'FontName', 'Times New Roman', 'FontSize', 16, 'FontWeight', 'bold');
    
    saveFolder = fullfile(pwd, 'SavedFigures');
    if ~exist(saveFolder, 'dir'), mkdir(saveFolder); end
    
    savefig(fig, fullfile(saveFolder, ['Layer_Specificity_' upper(algorithmName) '.fig']));
    print(fig, fullfile(saveFolder, ['Layer_Specificity_' upper(algorithmName) '.png']), '-dpng', '-r600');
end

% =========================================================================
% FUNCTION: PLOT PROBABILITY DISTRIBUTIONS FOR EACH LAYER
% =========================================================================

function plotLayerProbabilityDistributions(metricsPerLayer, numLayers, algorithmName)
    
    fig = figure('Name', ['Layer-wise Probability Distribution - ' upper(algorithmName)], ...
        'Color', 'w', 'Position', [100, 100, 1200, 800]);
    
    layerColors = [
        0.85, 0.33, 0.10;
        0.20, 0.55, 0.85;
        0.30, 0.70, 0.30
    ];
    
    for layer = 1:numLayers
        subplot(1, numLayers, layer);
        
        if isfield(metricsPerLayer(layer), 'probabilities')
            probData = metricsPerLayer(layer).probabilities;
            probData = probData(~isnan(probData) & probData > 0);
        else
            probData = [];
        end
        
        if isempty(probData)
            text(0.5, 0.5, 'No Data Available', ...
                'HorizontalAlignment', 'center', 'FontSize', 12);
            title(['Layer ' num2str(layer) ' - Probability Distribution'], ...
                'FontSize', 12, 'FontWeight', 'bold');
            continue;
        end
        
        hold on;
        
        nBins = min(15, max(5, round(sqrt(length(probData)) * 1.2)));
        h = histogram(probData, nBins, ...
            'Normalization', 'probability', ...
            'FaceColor', layerColors(layer, :), ...
            'EdgeColor', layerColors(layer, :)*0.5, ...
            'LineWidth', 1.2, ...
            'FaceAlpha', 0.7); %#ok<NASGU>
        
        [f, xi] = ksdensity(probData, 'Bandwidth', 0.05);
        f = f * (diff(xlim()) / nBins);
        plot(xi, f, '-', 'LineWidth', 2.5, 'Color', layerColors(layer, :)*0.6);
        
        meanVal = mean(probData);
        medianVal = median(probData);
        stdVal = std(probData);
        
        xline(meanVal, '--', 'Color', [0.0, 0.5, 0.0], 'LineWidth', 2);
        xline(medianVal, '-.', 'Color', [0.8, 0.4, 0.0], 'LineWidth', 2);
        
        statsStr = sprintf('N=%d\nMean=%.3f\nMedian=%.3f\nStd=%.3f', ...
            length(probData), meanVal, medianVal, stdVal);
        text(0.98, 0.95, statsStr, 'Units', 'normalized', ...
            'HorizontalAlignment', 'right', 'VerticalAlignment', 'top', ...
            'FontName', 'Times New Roman', 'FontSize', 9, ...
            'BackgroundColor', [1 1 1 0.7], 'EdgeColor', [0.5 0.5 0.5]);
        
        xlim([0, 1]);
        xlabel('Probability', 'FontName', 'Times New Roman', 'FontSize', 12);
        ylabel('Frequency', 'FontName', 'Times New Roman', 'FontSize', 12);
        
        title(['Layer ' num2str(layer)], ...
            'FontName', 'Times New Roman', 'FontSize', 13, 'FontWeight', 'bold');
        
        grid off;
        box on;
        
        hold off;
    end
    
    sgtitle(['Layer-wise Quantum State Probability Distribution - ' upper(algorithmName)], ...
        'FontName', 'Times New Roman', 'FontSize', 16, 'FontWeight', 'bold');
    
    saveFolder = fullfile(pwd, 'SavedFigures');
    if ~exist(saveFolder, 'dir'), mkdir(saveFolder); end
    
    savefig(fig, fullfile(saveFolder, ['Layer_Probability_Distribution_' upper(algorithmName) '.fig']));
    print(fig, fullfile(saveFolder, ['Layer_Probability_Distribution_' upper(algorithmName) '.png']), '-dpng', '-r600');
end

% =========================================================================
% FUNCTION: PLOT COMBINED LAYER VIOLIN PLOTS
% =========================================================================

function plotCombinedLayerViolinPlots(metricsPerLayer, numLayers, algorithmName)
    
    fig = figure('Name', ['Combined Layer Violin Plots - ' upper(algorithmName)], ...
        'Color', 'w', 'Position', [100, 100, 1400, 900]);
    
    layerColors = [
        0.85, 0.33, 0.10;
        0.20, 0.55, 0.85;
        0.30, 0.70, 0.30
    ];
    
    methodNames = {'ViennaRNA', 'MATLAB MFE', 'ProbKnot'};
    metricNames = {'Sensitivity', 'Specificity'};
    
    for metricIdx = 1:2
        for methodIdx = 1:3
            subplot(2, 3, (metricIdx-1)*3 + methodIdx);
            
            data = {};
            layerLabels = {};
            
            for layer = 1:numLayers
                if metricIdx == 1
                    if methodIdx == 1 && isfield(metricsPerLayer(layer), 'Vienna') && isfield(metricsPerLayer(layer).Vienna, 'sens')
                        d = metricsPerLayer(layer).Vienna.sens(~isnan(metricsPerLayer(layer).Vienna.sens));
                    elseif methodIdx == 2 && isfield(metricsPerLayer(layer), 'MatlabMFE') && isfield(metricsPerLayer(layer).MatlabMFE, 'sens')
                        d = metricsPerLayer(layer).MatlabMFE.sens(~isnan(metricsPerLayer(layer).MatlabMFE.sens));
                    elseif methodIdx == 3 && isfield(metricsPerLayer(layer), 'ProbKnot') && isfield(metricsPerLayer(layer).ProbKnot, 'sens')
                        d = metricsPerLayer(layer).ProbKnot.sens(~isnan(metricsPerLayer(layer).ProbKnot.sens));
                    else
                        d = [];
                    end
                else
                    if methodIdx == 1 && isfield(metricsPerLayer(layer), 'Vienna') && isfield(metricsPerLayer(layer).Vienna, 'spec')
                        d = metricsPerLayer(layer).Vienna.spec(~isnan(metricsPerLayer(layer).Vienna.spec));
                    elseif methodIdx == 2 && isfield(metricsPerLayer(layer), 'MatlabMFE') && isfield(metricsPerLayer(layer).MatlabMFE, 'spec')
                        d = metricsPerLayer(layer).MatlabMFE.spec(~isnan(metricsPerLayer(layer).MatlabMFE.spec));
                    elseif methodIdx == 3 && isfield(metricsPerLayer(layer), 'ProbKnot') && isfield(metricsPerLayer(layer).ProbKnot, 'spec')
                        d = metricsPerLayer(layer).ProbKnot.spec(~isnan(metricsPerLayer(layer).ProbKnot.spec));
                    else
                        d = [];
                    end
                end
                
                if ~isempty(d)
                    data{end+1} = d; %#ok<AGROW>
                    layerLabels{end+1} = ['L' num2str(layer)]; %#ok<AGROW>
                end
            end
            
            if isempty(data)
                text(0.5, 0.5, 'No Data', ...
                    'HorizontalAlignment', 'center', 'FontSize', 10);
                title([methodNames{methodIdx} ' - ' metricNames{metricIdx}], ...
                    'FontSize', 10, 'FontWeight', 'bold');
                continue;
            end
            
            hold on;
            positions = 1:length(data);
            maxWidth = 0.30;
            
            for i = 1:length(data)
                x = data{i};
                ygrid = linspace(0, 1, 300);
                
                if numel(x) > 2 && var(x) > 1e-6
                    bw = 0.08 * (std(x) / 0.5);
                    [f, yi] = ksdensity(x, ygrid, 'Bandwidth', max(0.02, bw));
                    f = f ./ max(f) * maxWidth;
                else
                    f = zeros(size(ygrid));
                    if ~isempty(x)
                        idx = max(1, min(round(mean(x)*299)+1, length(ygrid)));
                        f(idx) = maxWidth;
                    end
                    yi = ygrid;
                end
                
                xv = [positions(i) + f, fliplr(positions(i) - f)];
                yv = [yi, fliplr(yi)];
                
                patch(xv, yv, layerColors(i, :), ...
                    'FaceAlpha', 0.45, ...
                    'EdgeColor', layerColors(i, :), ...
                    'LineWidth', 1.5);
                
                q1 = prctile(x, 25);
                q3 = prctile(x, 75);
                plot([positions(i), positions(i)], [q1, q3], ...
                    '-', 'Color', [0.1, 0.1, 0.1], 'LineWidth', 3);
                
                medVal = median(x);
                scatter(positions(i), medVal, 60, 'k', 'filled', ...
                    'MarkerFaceColor', [0, 0, 0], ...
                    'MarkerEdgeColor', 'w', 'LineWidth', 1);
                
                meanVal = mean(x);
                scatter(positions(i), meanVal, 80, 'd', ...
                    'MarkerFaceColor', [0.95, 0.85, 0.15], ...
                    'MarkerEdgeColor', [0.3, 0.3, 0.3], 'LineWidth', 1.5);
            end
            
            xlim([0.5, length(data)+0.5]);
            ylim([-0.05, 1.05]);
            
            set(gca, 'XTick', positions, 'XTickLabel', layerLabels, ...
                'FontName', 'Times New Roman', 'FontSize', 10, ...
                'TickDir', 'out', 'Box', 'off');
            
            if methodIdx == 1 && metricIdx == 1
                ylabel('Sensitivity', 'FontName', 'Times New Roman', ...
                    'FontSize', 12, 'FontWeight', 'bold');
            elseif methodIdx == 1 && metricIdx == 2
                ylabel('Specificity', 'FontName', 'Times New Roman', ...
                    'FontSize', 12, 'FontWeight', 'bold');
            end
            
            title([methodNames{methodIdx} ' - ' metricNames{metricIdx}], ...
                'FontName', 'Times New Roman', 'FontSize', 11, 'FontWeight', 'bold');
            
            grid off;
            box off;
            yline(0.5, '--', 'Color', [0.6, 0.6, 0.6], 'LineWidth', 0.8, 'HandleVisibility', 'off');
            
            hold off;
        end
    end
    
    sgtitle(['Combined Layer Performance - ' upper(algorithmName)], ...
        'FontName', 'Times New Roman', 'FontSize', 16, 'FontWeight', 'bold');
    
    saveFolder = fullfile(pwd, 'SavedFigures');
    if ~exist(saveFolder, 'dir'), mkdir(saveFolder); end
    
    savefig(fig, fullfile(saveFolder, ['Combined_Layer_Violin_' upper(algorithmName) '.fig']));
    print(fig, fullfile(saveFolder, ['Combined_Layer_Violin_' upper(algorithmName) '.png']), '-dpng', '-r600');
end

% =========================================================================
% FUNCTION: PLOT PROFESSIONAL QUANTUM STATE PROBABILITY DISTRIBUTION
% =========================================================================

function plotProfessionalProbabilityDistribution(probData, algorithmName)
    
    if isempty(probData)
        fprintf('Warning: No probability data available for distribution plot\n');
        return;
    end
    
    fig = figure('Name', ['Quantum State Probability Distribution - ' upper(algorithmName)], ...
        'Color', 'w', 'Position', [400, 100, 800, 550]);
    
    ax = axes('Parent', fig, 'FontName', 'Times New Roman', 'FontSize', 13, ...
        'LineWidth', 1.5, 'Box', 'off', 'TickDir', 'out');
    hold(ax, 'on');
    
    nBins = min(20, max(5, round(sqrt(length(probData)) * 1.5)));
    
    h = histogram(probData, nBins, ...
        'Normalization', 'probability', ...
        'FaceColor', [0.15, 0.45, 0.75], ...
        'EdgeColor', [0.1, 0.3, 0.5], ...
        'LineWidth', 1.2, ...
        'FaceAlpha', 0.75);
    
    [f, xi] = ksdensity(probData, 'Bandwidth', 0.05);
    f = f * (diff(ax.XLim) / nBins);
    plot(xi, f, 'r-', 'LineWidth', 2.5, 'Color', [0.8, 0.2, 0.2]);
    
    meanProb = mean(probData);
    medianProb = median(probData);
    stdProb = std(probData);
    
    lineMean = xline(meanProb, '--', 'Color', [0.0, 0.5, 0.0], 'LineWidth', 2.5);
    lineMedian = xline(medianProb, '-.', 'Color', [0.8, 0.4, 0.0], 'LineWidth', 2.5);
    
    xFill = linspace(max(0, meanProb - stdProb), min(1, meanProb + stdProb), 50);
    yFill = ones(size(xFill)) * max(ylim()) * 0.08;
    fill([xFill, fliplr(xFill)], [yFill, zeros(size(yFill))], ...
        [0.8, 0.8, 0.9], 'FaceAlpha', 0.3, 'EdgeColor', 'none');
    
    xlim([0, 1]);
    xticks(0:0.1:1);
    xlabel('Probability of Selected Quantum State', ...
        'FontName', 'Times New Roman', 'FontSize', 14, 'FontWeight', 'bold');
    
    ylabel('Frequency', ...
        'FontName', 'Times New Roman', 'FontSize', 14, 'FontWeight', 'bold');
    
    title(['Distribution of Selected Quantum State Probabilities - ' upper(algorithmName)], ...
        'FontName', 'Times New Roman', 'FontSize', 15, 'FontWeight', 'bold');
    
    statsStr = sprintf(['N = %d\n' ...
        'Mean = %.3f (%.1f%%)\n' ...
        'Median = %.3f (%.1f%%)\n' ...
        'Std = %.3f (%.1f%%)'], ...
        length(probData), meanProb, meanProb*100, ...
        medianProb, medianProb*100, stdProb, stdProb*100);
    
    annotation('textbox', [0.78, 0.75, 0.2, 0.2], ...
        'String', statsStr, ...
        'FontName', 'Times New Roman', ...
        'FontSize', 11, ...
        'BackgroundColor', [0.98, 0.98, 0.98], ...
        'EdgeColor', [0.6, 0.6, 0.6], ...
        'LineWidth', 1, ...
        'LineStyle', '-', ...
        'VerticalAlignment', 'top', ...
        'HorizontalAlignment', 'left');
    
    legend([h, lineMean, lineMedian], ...
        {'Probability Distribution', ...
        sprintf('Mean = %.3f', meanProb), ...
        sprintf('Median = %.3f', medianProb)}, ...
        'Location', 'northeast', ...
        'FontName', 'Times New Roman', ...
        'FontSize', 11, ...
        'Box', 'off');
    
    grid off;
    hold off;
end

% =========================================================================
% CORE VQE FUNCTIONS WITH ENHANCED LOGGING
% =========================================================================

function results = runLayerVQE(hyperParams, validPairs, config, algorithmName, seqIndex, seqName)
    Q = hyperParams.numQubitsConfig;
    results.energies = zeros(config.numLayers, 1);
    results.bitstrings = cell(config.numLayers, 1);
    results.maxProbs = zeros(config.numLayers, 1);
    results.params = cell(config.numLayers, 1);
    results.histories = cell(config.numLayers, 1);
    results.probDistributions = cell(config.numLayers, 1);

    prevParams = [];

    fprintf('\n--- Starting Layer-VQE Execution for RNA #%d: %s (%d Layers Total) ---\n', ...
        seqIndex, seqName, config.numLayers);
    
    if strcmpi(algorithmName, 'PSO')
        fprintf('--- Optimizer: %s | Options: SwarmSize=%d, MaxIterations=%d ---\n', ...
            upper(algorithmName), config.swarmSize, config.maxIterPerLayer);
    elseif strcmpi(algorithmName, 'GA')
        fprintf('--- Optimizer: %s | Options: PopulationSize=%d, Generations=%d ---\n', ...
            upper(algorithmName), config.populationSize, config.maxIterPerLayer);
    elseif strcmpi(algorithmName, 'PatternSearch')
        fprintf('--- Optimizer: %s | Options: MaxIterations=%d, MeshTolerance=%.2e ---\n', ...
            upper(algorithmName), config.maxIterPerLayer, config.ps.MeshTolerance);
    elseif strcmpi(algorithmName, 'SimulatedAnnealing') || strcmpi(algorithmName, 'SA')
        fprintf('--- Optimizer: %s | Options: MaxIterations=%d, InitialTemperature=%.2f ---\n', ...
            upper(algorithmName), config.maxIterPerLayer, config.sa.InitialTemperature);
    elseif strcmpi(algorithmName, 'Surrogate')
        fprintf('--- Optimizer: %s | Options: MaxFunctionEvaluations=%d ---\n', ...
            upper(algorithmName), config.surrogate.MaxFunctionEvaluations);
    elseif strcmpi(algorithmName, 'SPSA')
        fprintf('--- Optimizer: %s | Options: MaxIterations=%d, a=%.4f, c=%.4f ---\n', ...
            upper(algorithmName), config.maxIterPerLayer, config.spsa.a, config.spsa.c);
    elseif strcmpi(algorithmName, 'COBYLA')
        fprintf('--- Optimizer: %s | Options: MaxFunctionEvaluations=%d, Tolerance=%.2e ---\n', ...
            upper(algorithmName), config.cobyla.MaxFunctionEvaluations, config.cobyla.Tolerance);
    end

    for layer = 1:config.numLayers
        newParamsCount = Q;
        totalParams = length(prevParams) + newParamsCount;

        fprintf('  [RNA #%d: %s] [Layer %d/%d] Initializing... (Total Variational Parameters: %d)\n', ...
            seqIndex, seqName, layer, config.numLayers, totalParams);

        objFunc = @(theta) layerVQEObjective(theta, hyperParams, validPairs, layer, config);
        lb = zeros(totalParams, 1);
        ub = 2*pi*ones(totalParams, 1);

        if strcmpi(algorithmName, 'PSO')
            [optParams, optEnergy] = runPSOOptimization(objFunc, totalParams, lb, ub, config, layer, seqIndex, seqName);
        elseif strcmpi(algorithmName, 'GA')
            [optParams, optEnergy] = runGAOptimization(objFunc, totalParams, lb, ub, config, layer, prevParams, seqIndex, seqName);
        elseif strcmpi(algorithmName, 'PatternSearch')
            [optParams, optEnergy] = runPatternSearchOptimization(objFunc, totalParams, lb, ub, config, layer, prevParams, seqIndex, seqName);
        elseif strcmpi(algorithmName, 'SimulatedAnnealing') || strcmpi(algorithmName, 'SA')
            [optParams, optEnergy] = runSimulatedAnnealingOptimization(objFunc, totalParams, lb, ub, config, layer, prevParams, seqIndex, seqName);
        elseif strcmpi(algorithmName, 'Surrogate')
            [optParams, optEnergy] = runSurrogateOptimization(objFunc, totalParams, lb, ub, config, layer, prevParams, seqIndex, seqName);
        elseif strcmpi(algorithmName, 'SPSA')
            [optParams, optEnergy] = runSPSAOptimization(objFunc, totalParams, lb, ub, config, layer, prevParams, seqIndex, seqName);
        elseif strcmpi(algorithmName, 'COBYLA')
            [optParams, optEnergy] = runCOBYLAOptimization(objFunc, totalParams, lb, ub, config, layer, prevParams, seqIndex, seqName);
        else
            error('Unknown optimization algorithm: %s', algorithmName);
        end

        results.energies(layer) = optEnergy;
        results.params{layer} = optParams;

        [~, bitstring, probs] = evaluateLayerState(optParams, hyperParams, validPairs, layer, config);
        results.bitstrings{layer} = char(bitstring);
        results.probDistributions{layer} = probs;

        [maxProb, ~] = max(probs);
        results.maxProbs(layer) = maxProb;

        if strcmpi(algorithmName, 'PSO')
            fprintf('  [RNA #%d: %s] [Layer %d Result] Optimizer=%s | SwarmSize=%d | MaxIter=%d | Energy = %8.4f | Best Bitstring = |%s> | Max Prob = %.4f (%.2f%%)\n', ...
                seqIndex, seqName, layer, upper(algorithmName), config.swarmSize, config.maxIterPerLayer, optEnergy, char(bitstring), maxProb, maxProb * 100);
        elseif strcmpi(algorithmName, 'GA')
            fprintf('  [RNA #%d: %s] [Layer %d Result] Optimizer=%s | PopulationSize=%d | Generations=%d | Energy = %8.4f | Best Bitstring = |%s> | Max Prob = %.4f (%.2f%%)\n', ...
                seqIndex, seqName, layer, upper(algorithmName), config.populationSize, config.maxIterPerLayer, optEnergy, char(bitstring), maxProb, maxProb * 100);
        elseif strcmpi(algorithmName, 'PatternSearch')
            fprintf('  [RNA #%d: %s] [Layer %d Result] Optimizer=%s | MaxIter=%d | Energy = %8.4f | Best Bitstring = |%s> | Max Prob = %.4f (%.2f%%)\n', ...
                seqIndex, seqName, layer, upper(algorithmName), config.maxIterPerLayer, optEnergy, char(bitstring), maxProb, maxProb * 100);
        elseif strcmpi(algorithmName, 'SimulatedAnnealing') || strcmpi(algorithmName, 'SA')
            fprintf('  [RNA #%d: %s] [Layer %d Result] Optimizer=%s | MaxIter=%d | InitTemp=%.2f | Energy = %8.4f | Best Bitstring = |%s> | Max Prob = %.4f (%.2f%%)\n', ...
                seqIndex, seqName, layer, upper(algorithmName), config.maxIterPerLayer, config.sa.InitialTemperature, optEnergy, char(bitstring), maxProb, maxProb * 100);
        elseif strcmpi(algorithmName, 'Surrogate')
            fprintf('  [RNA #%d: %s] [Layer %d Result] Optimizer=%s | MaxEval=%d | Energy = %8.4f | Best Bitstring = |%s> | Max Prob = %.4f (%.2f%%)\n', ...
                seqIndex, seqName, layer, upper(algorithmName), config.surrogate.MaxFunctionEvaluations, optEnergy, char(bitstring), maxProb, maxProb * 100);
        elseif strcmpi(algorithmName, 'SPSA')
            fprintf('  [RNA #%d: %s] [Layer %d Result] Optimizer=%s | MaxIter=%d | Energy = %8.4f | Best Bitstring = |%s> | Max Prob = %.4f (%.2f%%)\n', ...
                seqIndex, seqName, layer, upper(algorithmName), config.maxIterPerLayer, optEnergy, char(bitstring), maxProb, maxProb * 100);
        elseif strcmpi(algorithmName, 'COBYLA')
            fprintf('  [RNA #%d: %s] [Layer %d Result] Optimizer=%s | MaxEval=%d | Tol=%.2e | Energy = %8.4f | Best Bitstring = |%s> | Max Prob = %.4f (%.2f%%)\n', ...
                seqIndex, seqName, layer, upper(algorithmName), config.cobyla.MaxFunctionEvaluations, config.cobyla.Tolerance, optEnergy, char(bitstring), maxProb, maxProb * 100);
        end

        prevParams = optParams;
    end
end

function [optParams, optEnergy] = runPSOOptimization(objFunc, totalParams, lb, ub, config, layer, seqIndex, seqName)
    global psoHistory; %#ok<GVMIS>
    psoHistory = []; %#ok<NASGU>

    options = optimoptions('particleswarm', ...
        'SwarmSize', config.swarmSize, ...
        'MaxIterations', config.maxIterPerLayer, ...
        'Display', 'off', ...
        'OutputFcn', @psoOutputFcn);

    fprintf('  [RNA #%d: %s] [Layer %d] Running PSO optimizer (SwarmSize=%d, MaxIterations=%d, Display=off)\n', ...
        seqIndex, seqName, layer, config.swarmSize, config.maxIterPerLayer);

    [optParams, optEnergy] = particleswarm(objFunc, totalParams, lb, ub, options);
end

function [optParams, optEnergy] = runGAOptimization(objFunc, totalParams, lb, ub, config, layer, prevParams, seqIndex, seqName)
    global gaHistory; %#ok<GVMIS>
    gaHistory = []; %#ok<NASGU>

    initialPopulation = 2*pi*rand(config.populationSize, totalParams);
    
    if ~isempty(prevParams)
        initialPopulation(1, 1:length(prevParams)) = prevParams(:)';
        initialPopulation(1, length(prevParams)+1:end) = 2*pi*rand(1, totalParams - length(prevParams));
    end

    options = optimoptions('ga', ...
        'PopulationSize', config.populationSize, ...
        'Generations', config.maxIterPerLayer, ...
        'Display', 'iter', ...
        'InitialPopulationMatrix', initialPopulation, ...
        'EliteCount', max(1, ceil(0.10*config.populationSize)), ...
        'CrossoverFraction', 0.8, ...
        'MutationFcn', @mutationadaptfeasible, ...
        'OutputFcn', @gaOutputFcn);

    fprintf('  [RNA #%d: %s] [Layer %d] Running GA optimizer (PopulationSize=%d, Generations=%d, Display=iter)\n', ...
        seqIndex, seqName, layer, config.populationSize, config.maxIterPerLayer);

    [optParams, optEnergy] = ga(objFunc, totalParams, [], [], [], [], lb, ub, [], options);
end

function [optParams, optEnergy] = runPatternSearchOptimization(objFunc, totalParams, lb, ub, config, layer, prevParams, seqIndex, seqName)
    global psHistory; %#ok<GVMIS>
    psHistory = []; %#ok<NASGU>

    if ~isempty(prevParams)
        newParams = rand(totalParams - length(prevParams), 1) * 2 * pi;
        theta0 = [prevParams(:); newParams(:)];
    else
        theta0 = rand(totalParams, 1) * 2 * pi;
    end

    options = optimoptions('patternsearch', ...
        'MaxIterations', config.maxIterPerLayer, ...
        'MeshTolerance', config.ps.MeshTolerance, ...
        'StepTolerance', config.ps.StepTolerance, ...
        'Display', 'iter', ...
        'OutputFcn', @psOutputFcn);

    fprintf('  [RNA #%d: %s] [Layer %d] Running Pattern Search optimizer (MaxIter=%d, Display=iter)\n', ...
        seqIndex, seqName, layer, config.maxIterPerLayer);

    [optParams, optEnergy] = patternsearch(objFunc, theta0, [], [], [], [], lb, ub, [], options);
end

function [optParams, optEnergy] = runSimulatedAnnealingOptimization(objFunc, totalParams, lb, ub, config, layer, prevParams, seqIndex, seqName)
    global saHistory; %#ok<GVMIS>
    saHistory = []; %#ok<NASGU>

    if ~isempty(prevParams)
        newParams = rand(totalParams - length(prevParams), 1) * 2 * pi;
        theta0 = [prevParams(:); newParams(:)];
    else
        theta0 = rand(totalParams, 1) * 2 * pi;
    end

    options = optimoptions('simulannealbnd', ...
        'MaxIterations', config.maxIterPerLayer, ...
        'InitialTemperature', config.sa.InitialTemperature, ...
        'ReannealInterval', config.sa.ReannealInterval, ...
        'Display', 'iter', ...
        'OutputFcn', @saOutputFcn);

    fprintf('  [RNA #%d: %s] [Layer %d] Running Simulated Annealing optimizer (MaxIter=%d, InitTemp=%.2f, Display=iter)\n', ...
        seqIndex, seqName, layer, config.maxIterPerLayer, config.sa.InitialTemperature);

    [optParams, optEnergy] = simulannealbnd(objFunc, theta0, lb, ub, options);
end

function [optParams, optEnergy] = runSurrogateOptimization(objFunc, totalParams, lb, ub, config, layer, prevParams, seqIndex, seqName)
    if ~isempty(prevParams)
        newParams = rand(totalParams - length(prevParams), 1) * 2 * pi;
        theta0 = [prevParams(:); newParams(:)];
    else
        theta0 = rand(totalParams, 1) * 2 * pi;
    end

    options = optimoptions("surrogateopt", ...
        "MaxFunctionEvaluations", config.surrogate.MaxFunctionEvaluations, ...
        "PlotFcn", "optimplotfval", ...
        "InitialPoints", theta0);

    fprintf('  [RNA #%d: %s] [Layer %d] Running Surrogate optimizer (MaxEval=%d)\n', ...
        seqIndex, seqName, layer, config.surrogate.MaxFunctionEvaluations);

    [optParams, optEnergy] = surrogateopt(objFunc, lb, ub, [], [], [], [], [], options);
end

function [optParams, optEnergy] = runSPSAOptimization(objFunc, totalParams, lb, ub, config, layer, prevParams, seqIndex, seqName)
    if ~isempty(prevParams)
        newParams = rand(totalParams - length(prevParams), 1) * 2 * pi;
        theta0 = [prevParams(:); newParams(:)];
    else
        theta0 = rand(totalParams, 1) * 2 * pi;
    end

    fprintf('  [RNA #%d: %s] [Layer %d] Running SPSA optimizer (MaxIter=%d, a=%.4f, c=%.4f)\n', ...
        seqIndex, seqName, layer, config.maxIterPerLayer, config.spsa.a, config.spsa.c);

    [optParams, optEnergy, ~] = optimizeSPSA(objFunc, theta0, lb, ub, config.maxIterPerLayer, config.spsa);
end

function [optParams, optEnergy] = runCOBYLAOptimization(objFunc, totalParams, lb, ub, config, layer, prevParams, seqIndex, seqName)
    if ~isempty(prevParams)
        newParams = rand(totalParams - length(prevParams), 1) * 2 * pi;
        theta0 = [prevParams(:); newParams(:)];
    else
        theta0 = rand(totalParams, 1) * 2 * pi;
    end

    options = optimoptions('fmincon', ...
        'Algorithm', 'interior-point', ...
        'MaxFunctionEvaluations', config.cobyla.MaxFunctionEvaluations, ...
        'OptimalityTolerance', config.cobyla.Tolerance, ...
        'StepTolerance', config.cobyla.Tolerance, ...
        'Display', 'iter', ...
        'PlotFcn', @optimplotfval);

    fprintf('  [RNA #%d: %s] [Layer %d] Running COBYLA-style optimizer (MaxEval=%d, Tol=%.2e, Display=iter)\n', ...
        seqIndex, seqName, layer, config.cobyla.MaxFunctionEvaluations, config.cobyla.Tolerance);

    [optParams, optEnergy] = fmincon(objFunc, theta0, [], [], [], [], lb, ub, [], options);
end

function stop = psoOutputFcn(optimValues, state)
    global psoHistory %#ok<GVMIS>
    stop = false;
    if strcmp(state, 'iter')
        psoHistory = [psoHistory; optimValues.iteration, optimValues.bestfval, mean(optimValues.swarmfvals)]; %#ok<AGROW>
    end
end

function [state, options, optchanged] = gaOutputFcn(options, state, flag)
    global gaHistory %#ok<GVMIS>
    optchanged = false;
    if strcmp(flag, 'iter')
        currentBestFitness = state.Best(end);
        currentMeanFitness = mean(state.Score);
        gaHistory = [gaHistory; state.Generation, currentBestFitness, currentMeanFitness]; %#ok<AGROW>
    end
end

function [stop, options, optchanged] = psOutputFcn(optimvalues, options, flag)
    global psHistory %#ok<GVMIS>
    stop = false;
    optchanged = false;
    if strcmp(flag, 'iter')
        psHistory = [psHistory; optimvalues.iteration, optimvalues.fval, optimvalues.meshsize]; %#ok<AGROW>
    end
end

function [stop, options, optchanged] = saOutputFcn(options, optimvalues, flag)
    global saHistory %#ok<GVMIS>
    stop = false;
    optchanged = false;
    if strcmp(flag, 'iter')
        saHistory = [saHistory; optimvalues.iteration, optimvalues.bestfval, optimvalues.fval]; %#ok<AGROW>
    end
end

function energy = layerVQEObjective(theta, hyperParams, validPairs, layer, config)
    [energy, ~, ~] = evaluateLayerState(theta, hyperParams, validPairs, layer, config);
end

function [ansatz, psi] = createLayeredAnsatzCircuit(theta, Q, numLayers)
    gates = [];
    paramIdx = 1;
    
    for layer = 1:numLayers
        if paramIdx <= length(theta)
            for q = 1:Q
                if paramIdx <= length(theta)
                    gates = [gates, ryGate(q, theta(paramIdx))]; %#ok<AGROW>
                    paramIdx = paramIdx + 1;
                end
            end
            for q = 1:Q-1
                gates = [gates, czGate(q, q+1)]; %#ok<AGROW>
            end
        end
    end
    ansatz = quantumCircuit(gates);
    qState = simulate(ansatz);
    psi = qState.Amplitudes;
end

function [energy, bestBitstring, probs] = evaluateLayerState(theta, hyperParams, validPairs, layer, config)
    Q = hyperParams.numQubitsConfig;
    [~, psi] = createLayeredAnsatzCircuit(theta, Q, layer);
    probs = abs(psi).^2;
    probs = probs / sum(probs);

    numShots = config.numShots;
    samples = randsample(length(probs), numShots, true, probs);
    energies = zeros(numShots, 1);

    for s = 1:numShots
        bitstring = dec2bin(samples(s)-1, Q);
        energies(s) = energyRNA(bitstring, hyperParams, validPairs);
    end

    sortedE = sort(energies);
    cutoff = max(1, floor(config.alpha * numShots));
    energy = mean(sortedE(1:cutoff));

    [~, maxIdx] = max(probs);
    bestBitstring = dec2bin(maxIdx-1, Q);
end

function E = energyRNA(bitstring, hyperParams, validPairs)
    rewardValid = -2.0;
    stackBonus = -1.0;
    penaltyReuse = +8.0;
    penaltyCross = +0.5;

    seq = hyperParams.RNA;
    pairs = hyperParams.pairs;
    N = length(seq);

    bits = char(bitstring(:)');
    selIdx = find(bits == '1');
    E = 0;

    for s = 1:numel(selIdx)
        q = selIdx(s);
        i = pairs(q, 1);
        j = pairs(q, 2);
        if (j-i) > 2 && isValidPair(seq(i), seq(j), validPairs)
            E = E + rewardValid;
        end
    end

    for s = 1:numel(selIdx)
        q = selIdx(s);
        i = pairs(q, 1);
        j = pairs(q, 2);
        hasInnerSel = any(pairs(selIdx, 1) == i+1 & pairs(selIdx, 2) == j-1);
        if hasInnerSel
            E = E + stackBonus;
        end
    end

    used = zeros(1, N);
    for s = 1:numel(selIdx)
        q = selIdx(s);
        used(pairs(q, 1)) = used(pairs(q, 1)) + 1;
        used(pairs(q, 2)) = used(pairs(q, 2)) + 1;
    end
    E = E + penaltyReuse * sum(max(0, used-1));

    for a = 1:numel(selIdx)
        i = pairs(selIdx(a), 1);
        j = pairs(selIdx(a), 2);
        for b = a+1:numel(selIdx)
            k = pairs(selIdx(b), 1);
            l = pairs(selIdx(b), 2);
            if (i < k && k < j && j < l) || (k < i && i < l && l < j)
                E = E + penaltyCross;
            end
        end
    end
end

function tf = isValidPair(bi, bj, validPairs)
    pairStr = string(bi) + string(bj);
    tf = any(validPairs == pairStr);
end

function printQubitMapping(pairs, seq)
    if isempty(pairs), return; end
    fprintf("Qubit Mapping (Qubit q -> RNA Pair (i,j)):\n");
    for q = 1:size(pairs, 1)
        i = pairs(q, 1);
        j = pairs(q, 2);
        fprintf("  Qubit %2d : Pair (%2d,%2d) -> %s-%s\n", q, i, j, seq(i), seq(j));
    end
end

function printSelectedPairs(labelText, bitstring, pairs, seq)
    bitStr = char(bitstring);
    sel = find(bitStr == '1');
    fprintf("%s: ", labelText);
    if isempty(sel)
        fprintf("<none / fully unpaired>\n");
        return;
    end

    outStr = '';
    for k = 1:numel(sel)
        q = sel(k);
        i = pairs(q, 1);
        j = pairs(q, 2);
        pairItem = sprintf("(%d,%d)[%s-%s]", i, j, seq(i), seq(j));
        if isempty(outStr)
            outStr = pairItem;
        else
            outStr = [outStr, ', ', pairItem]; %#ok<AGROW>
        end
    end
    fprintf('%s\n', outStr);
end

% =========================================================================
% SPSA OPTIMIZER CORE FUNCTION
% =========================================================================

function [bestTheta, bestEnergy, history] = optimizeSPSA(objFunc, theta0, lb, ub, maxIter, spsaParams)
    theta = theta0(:);
    p = length(theta);

    a = spsaParams.a;
    c = spsaParams.c;
    alpha = spsaParams.alpha;
    gamma = spsaParams.gamma;
    A = spsaParams.A;

    initEnergy = objFunc(theta);
    bestEnergy = initEnergy;
    bestTheta = theta;

    history = zeros(maxIter, 3);

    for k = 1:maxIter
        ak = a / ((k + A)^alpha);
        ck = c / (k^gamma);

        delta = 2 * (rand(p, 1) > 0.5) - 1;

        theta_plus = theta + ck * delta;
        theta_minus = theta - ck * delta;

        theta_plus = max(min(theta_plus, ub), lb);
        theta_minus = max(min(theta_minus, ub), lb);

        y_plus = objFunc(theta_plus);
        y_minus = objFunc(theta_minus);

        g_hat = (y_plus - y_minus) ./ (2 * ck * delta);

        theta = theta - ak * g_hat;
        theta = max(min(theta, ub), lb);

        currentEnergy = objFunc(theta);

        if currentEnergy < bestEnergy
            bestEnergy = currentEnergy;
            bestTheta = theta;
        end

        history(k, :) = [k, bestEnergy, currentEnergy];

        if mod(k, 5) == 0 || k == 1 || k == maxIter
            fprintf('      SPSA Iter %3d/%d: Best = %8.4f | Current = %8.4f | ak = %.4f, ck = %.4f\n', ...
                k, maxIter, bestEnergy, currentEnergy, ak, ck);
        end
    end
end

% =========================================================================
% DOT-BRACKET & METRIC COMPUTATION FUNCTIONS
% =========================================================================

function dbStr = bitstringToDotBracket(bitstring, pairs, N)
    dbArray = repmat('.', 1, N);
    bitStr = char(bitstring);
    selIdx = find(bitStr == '1');
    for k = 1:numel(selIdx)
        q = selIdx(k);
        i = pairs(q, 1);
        j = pairs(q, 2);
        dbArray(i) = '(';
        dbArray(j) = ')';
    end
    dbStr = char(dbArray);
end

function pairSet = dotBracketToPairs(dbStr)
    pairSet = [];
    stack = [];
    for idx = 1:length(dbStr)
        if dbStr(idx) == '('
            stack = [stack, idx]; %#ok<AGROW>
        elseif dbStr(idx) == ')'
            if ~isempty(stack)
                openIdx = stack(end);
                stack(end) = [];
                pairSet = [pairSet; openIdx, idx]; %#ok<AGROW>
            end
        end
    end
    if ~isempty(pairSet)
        pairSet = sortrows(pairSet);
    end
end

function [sens, spec] = calculateSensSpec(predDB, refDB)
    if isempty(refDB) || strcmp(strtrim(refDB), 'N/A')
        sens = NaN;
        spec = NaN;
        return;
    end

    predPairs = dotBracketToPairs(predDB);
    refPairs = dotBracketToPairs(refDB);

    nPred = size(predPairs, 1);
    nRef = size(refPairs, 1);

    if nPred == 0 && nRef == 0
        sens = 1.0;
        spec = 1.0;
        return;
    elseif nPred == 0 && nRef > 0
        sens = 0.0;
        spec = 1.0;
        return;
    elseif nPred > 0 && nRef == 0
        sens = 1.0;
        spec = 0.0;
        return;
    end

    tp = 0;
    for k = 1:nPred
        p = predPairs(k, :);
        if any(refPairs(:, 1) == p(1) & refPairs(:, 2) == p(2))
            tp = tp + 1;
        end
    end

    sens = tp / nRef;
    spec = tp / nPred;
end

function printBenchmarkStats(methodName, sensVec, specVec)
    sensClean = sensVec(~isnan(sensVec));
    specClean = specVec(~isnan(specVec));

    fprintf('Method: %-15s | Sensitivity: Mean = %.3f (+-%.3f), Median = %.3f\n', ...
        methodName, mean(sensClean), std(sensClean), median(sensClean));
    fprintf('                        | Specificity: Mean = %.3f (+-%.3f), Median = %.3f\n', ...
        mean(specClean), std(specClean), median(specClean));
    fprintf('-------------------------------------------------------------------------\n');
end

% =========================================================================
% AUTOMATIC FIGURE AND CONSOLE LOG SAVING
% =========================================================================

function saveAllOpenFigures(saveFolder, action, sequenceName, algorithmName)
    persistent runFolder;
    persistent logFile;
    persistent diaryIsActive;

    if nargin < 2 || isempty(action), action = 'figures'; end
    if nargin < 3 || isempty(sequenceName), sequenceName = 'Run'; end
    if nargin < 4 || isempty(algorithmName), algorithmName = 'Algorithm'; end

    sequenceName = regexprep(char(sequenceName), '[<>:"/\\|?*\s]', '_');
    algorithmName = regexprep(char(algorithmName), '[<>:"/\\|?*\s]', '_');

    switch lower(action)
        case 'start'
            if ~exist(saveFolder, 'dir'), mkdir(saveFolder); end
            diary off;
            timeStamp = datestr(now, 'yyyy-mm-dd_HH-MM-SS'); %#ok<TNOW1,DATST>
            runFolder = fullfile(saveFolder, ['Run_' sequenceName '_' algorithmName '_' timeStamp]);
            if ~exist(runFolder, 'dir'), mkdir(runFolder); end

            logFile = fullfile(runFolder, ['console_logs_' sequenceName '_' algorithmName '_' timeStamp '.txt']);
            diary(logFile);
            diaryIsActive = true;

            fprintf('\n========================================\n');
            fprintf('Console logging started.\n');
            fprintf('Optimization Algorithm: %s\n', upper(algorithmName));
            fprintf('Output folder: %s\n', runFolder);
            fprintf('========================================\n\n');

        case 'finish'
            if isempty(runFolder) || ~exist(runFolder, 'dir')
                if ~exist(saveFolder, 'dir'), mkdir(saveFolder); end
                timeStamp = datestr(now, 'yyyy-mm-dd_HH-MM-SS'); %#ok<TNOW1,DATST>
                runFolder = fullfile(saveFolder, ['Run_' sequenceName '_' algorithmName '_' timeStamp]);
                if ~exist(runFolder, 'dir'), mkdir(runFolder); end
            end

            if ~isempty(diaryIsActive) && diaryIsActive
                fprintf('\n========================================\n');
                fprintf('Execution completed. Saving all open figures.\n');
                fprintf('========================================\n');
                diary off;
                diaryIsActive = false;
            end

            saveOpenFiguresToFolder(runFolder);
            fprintf('\nAll figures and logs saved in:\n%s\n', runFolder);
    end
end

function saveOpenFiguresToFolder(runFolder)
    figHandles = findall(groot, 'Type', 'figure');
    if isempty(figHandles), return; end

    fprintf('\nSaving %d open figure(s)...\n', length(figHandles));
    for k = 1:length(figHandles)
        fig = figHandles(k);
        figName = get(fig, 'Name');
        if isempty(figName)
            figName = sprintf('Figure_%d', get(fig, 'Number'));
        end
        safeName = regexprep(figName, '[<>:"/\\|?*]', '_');
        safeName = strtrim(safeName);
        fileName = sprintf('%02d_%s.fig', k, safeName);
        filePath = fullfile(runFolder, fileName);
        try
            savefig(fig, filePath);
            fprintf('Saved: %s\n', fileName);
        catch ME
            fprintf('Could not save figure %d: %s\n', k, ME.message);
        end
    end
end