%% DIRISA MATLAB Challenge 2026 - Challenge 1
% Predicts each test customer's probability of default, selects loan offers
% within the R1,000,000 capital pool, and writes submission.csv.
% Requires train.csv and test.csv in the same folder or in Challenge_1_datasets.

clear; clc; close all;
rng(42);  % fixed seed for reproducibility

%% 1. Load data and parameters
[trainTbl, testTbl, dataDir] = loadData();
P = challengeParams();
fprintf("Data folder: %s\n", dataDir);
fprintf("train: %d rows x %d cols | test: %d rows x %d cols\n", ...
    height(trainTbl), width(trainTbl), height(testTbl), width(testTbl));

%%
% *Load:* reads train.csv (10,000 customers), test.csv (2,000 customers),
% and the brief's fixed parameters in P.
%
% Local functions are placed at the end of the script so it runs cleanly
% across older MATLAB versions as well as R2024a and newer.

%% 2. Data checks
fprintf("\nMissing values per column (train):\n");
disp(array2table(sum(ismissing(trainTbl)), ...
    "VariableNames", trainTbl.Properties.VariableNames));
fprintf("Missing values per column (test):\n");
disp(array2table(sum(ismissing(testTbl)), ...
    "VariableNames", testTbl.Properties.VariableNames));
fprintf("Duplicate customer_ids - train: %d | test: %d\n", ...
    height(trainTbl) - numel(unique(trainTbl.customer_id)), ...
    height(testTbl)  - numel(unique(testTbl.customer_id)));
fprintf("customer_ids in both train and test: %d\n", ...
    numel(intersect(trainTbl.customer_id, testTbl.customer_id)));
fprintf("Default rate (train): %.4f\n\n", mean(trainTbl.label_default_12m));
disp(groupcounts(trainTbl, "contract_type"));

%%
% *Data checks:* confirms there are no missing values, no duplicate IDs,
% and no overlap between train and test. Roughly 19% of training customers
% defaulted within 12 months.

%% 3. Features - Siya
[Xtrain, Xtest, featureNames] = buildFeatures(trainTbl, testTbl);
yTrain = trainTbl.label_default_12m;

%%
% *Features:* builds 12 features per customer (7 raw/logged columns,
% 2 ratios, and 3 binary flags). Clipping and scaling parameters are
% learned from the training data only.

%% 4. Validation - Kaitlin
report = validateModel(Xtrain, yTrain, @predictDefault, featureNames);
disp(report);

%%
% *Validation:* runs 5-fold cross-validation on the training set to check
% ranking (AUC) and probability calibration across 10 deciles.

%% 5. Model - Shaylin
[pTest, mdl] = predictDefault(Xtrain, yTrain, Xtest, featureNames);

%%
% *Model:* fits a logistic regression on all 10,000 training customers to
% predict each test customer's default probability p_i. Chosen over boosted
% trees for better probability calibration and higher 5-fold expected profit.

%% 6. Best offer per customer - JD
candidates = chooseOffers(testTbl, pTest, P);

%%
% *Offers:* picks each customer's maximum permitted 12-month loan if
% expected profit is positive, and makes no offer otherwise.

%% 7. Budget allocation within R1M - Atlehang
submission = allocateBudget(candidates, testTbl, P);

%%
% *Budget:* ranks profitable offers by expected profit per rand and funds
% them until the R1,000,000 pool is exhausted, skipping offers that exceed
% the remaining balance and using any profitable remainder.

%% 8. Write submission
checkSubmission(submission, testTbl, P);
fprintf("Offers funded:         %d of %d customers\n", ...
    sum(submission.L_i > 0), height(submission));
fprintf("Total lent:            R%.2f of R%.0f\n", sum(submission.L_i), P.capitalPool);
fprintf("Total expected profit: R%.2f\n", ...
    sum(expectedProfit(submission.L_i, submission.n_i, submission.p_i, P)));
outFile = fullfile(pwd, "submission.csv");
writetable(submission, outFile);
fprintf("Wrote %s\n", outFile);

%%
% *Write submission:* validates the table against the brief's rules, prints
% summary totals, and writes submission.csv.

%% Local functions

%% loadData
% Finds and reads train.csv and test.csv from a Challenge_1_datasets
% subfolder or the script/working directory. Throws an error if either file
% cannot be found.
function [trainTbl, testTbl, dataDir] = loadData()
    here = string(fileparts(mfilename("fullpath")));
    candidates = [fullfile(here, "Challenge_1_datasets"), here, ...
                  fullfile(string(pwd), "Challenge_1_datasets"), string(pwd)];

    dataDir = "";
    for c = candidates
        if isfile(fullfile(c, "train.csv")) && isfile(fullfile(c, "test.csv"))
            dataDir = c;
            break
        end
    end
    if dataDir == ""
        error("loadData:notFound", ...
            "Could not find train.csv and test.csv. Looked in: %s", ...
            strjoin(candidates, " | "));
    end

    trainTbl = readtable(fullfile(dataDir, "train.csv"), "TextType", "string");
    testTbl  = readtable(fullfile(dataDir, "test.csv"),  "TextType", "string");
end

%% challengeParams
% Returns a struct containing the fixed financial and rule parameters from
% the brief, including interest rate, cost of funds, recovery rate, capital
% pool, and loan limits. Centralising them ensures every function uses
% identical values.
function P = challengeParams()
    P.APR             = 0.20;    % annual interest rate
    P.costOfFunds     = 0.05;    % annual
    P.recoveryRate    = 0.30;    % fraction of defaulted principal recovered
    P.originationCost = 30;      % R per loan
    P.capitalPool     = 1e6;     % R, total disbursed across accepted offers
    P.minLoan         = 100;     % R
    P.maxLoanCap      = 10000;   % R; L_max = min(2 * monthly_arpu, maxLoanCap)
    P.terms           = [6 12];  % months
end

%% expectedProfit
% Computes expected profit per loan using the brief's formula given loan
% amounts L, terms n (months), default probabilities p, and parameters P.
% Rows with no offer (L == 0) return a profit of 0.
function profit = expectedProfit(L, n, p, P)
    interest = L .* P.APR .* (n / 12);
    loss     = p .* L .* (1 - P.recoveryRate);
    funding  = L .* P.costOfFunds .* (n / 12);
    profit   = interest - loss - funding - P.originationCost;
    profit(L == 0) = 0;
end

%% checkSubmission
% Validates the final submission table against the brief's rules, checking
% column names, customer IDs, probability and term bounds, and loan limits.
% Throws an error if a hard rule is broken and warns if total lending
% exceeds the capital pool.
function checkSubmission(submission, testTbl, P)
    % Columns
    expected = ["customer_id", "p_i", "L_i", "n_i"];
    actual = string(submission.Properties.VariableNames);
    assert(isequal(actual, expected), ...
        "Columns must be exactly customer_id, p_i, L_i, n_i (got: %s).", ...
        strjoin(actual, ", "));

    % One row per test customer
    assert(height(submission) == height(testTbl), ...
        "Need one row per test customer (got %d rows, expected %d).", ...
        height(submission), height(testTbl));
    assert(isequal(sort(submission.customer_id), sort(testTbl.customer_id)), ...
        "customer_id values must match test.csv exactly.");

    p = submission.p_i;
    L = submission.L_i;
    n = submission.n_i;
    offered = L > 0;

    assert(all(p >= 0 & p <= 1), "p_i must be between 0 and 1.");
    assert(all(L >= 0), "L_i cannot be negative.");
    assert(all(ismember(n, [0 6 12])), "n_i must be 0, 6 or 12.");
    assert(all(n(offered) ~= 0), "n_i must be 6 or 12 when L_i > 0.");

    % Loan limits
    [~, idx] = ismember(submission.customer_id, testTbl.customer_id);
    Lmax = min(2 * testTbl.monthly_arpu(idx), P.maxLoanCap);
    assert(all(L(offered) >= P.minLoan), ...
        "Every offer must be at least R%d.", P.minLoan);
    assert(all(L(offered) <= Lmax(offered)), ...
        "Every offer must be at most min(2 * monthly_arpu, R%d).", P.maxLoanCap);

    % Capital pool
    total = sum(L);
    if total > P.capitalPool
        warning("checkSubmission:overPool", ...
            "Total requested R%.2f is over the R%.0f pool; the organisers would trim offers by profit per rand.", ...
            total, P.capitalPool);
    end

    fprintf("Submission OK: %d offers, R%.2f of R%.0f pool used.\n", ...
        nnz(offered), total, P.capitalPool);
end

%% buildFeatures
% Converts trainTbl and testTbl into 12 numeric features per customer,
% including log-transformed monetary columns, ratios, and binary risk flags.
% Percentile clipping (1st to 99th) and z-score scaling are fitted on the
% training set only and applied to both tables.
function [Xtrain, Xtest, featureNames] = buildFeatures(trainTbl, testTbl)
    % Step 1: read raw numeric columns
    nTrain = height(trainTbl);
    nTest  = height(testTbl);

    arpuTrain       = double(trainTbl.monthly_arpu);
    tenureTrain     = double(trainTbl.tenure_months);
    lateTrain       = double(trainTbl.num_late_payments_12m);
    daysTrain       = double(trainTbl.days_since_last_payment);
    balanceTrain    = double(trainTbl.outstanding_balance);
    complaintsTrain = double(trainTbl.complaints_count);

    arpuTest        = double(testTbl.monthly_arpu);
    tenureTest      = double(testTbl.tenure_months);
    lateTest        = double(testTbl.num_late_payments_12m);
    daysTest        = double(testTbl.days_since_last_payment);
    balanceTest     = double(testTbl.outstanding_balance);
    complaintsTest  = double(testTbl.complaints_count);

    % Step 2: encode contract_type as 0/1 (postpaid = 1)
    postpaidTrain = double(string(trainTbl.contract_type) == "postpaid");
    postpaidTest  = double(string(testTbl.contract_type) == "postpaid");

    % Step 3: engineer ratios and risk flags
    balanceToArpuTrain = balanceTrain ./ arpuTrain;
    balanceToArpuTest  = balanceTest  ./ arpuTest;

    monthsTrain   = min(tenureTrain, 12);
    monthsTest    = min(tenureTest, 12);
    lateRateTrain = lateTrain ./ monthsTrain;
    lateRateTest  = lateTest  ./ monthsTest;

    lateCappedTrain  = min(lateTrain, 4);
    lateCappedTest   = min(lateTest, 4);
    anyLateTrain     = double(lateTrain > 0);
    anyLateTest      = double(lateTest > 0);
    overdueTrain     = double(daysTrain > 60);
    overdueTest      = double(daysTest > 60);
    newCustomerTrain = double(tenureTrain <= 6);
    newCustomerTest  = double(tenureTest <= 6);

    % Step 4: apply log(1 + x) to skewed monetary columns
    logArpuTrain          = log(1 + arpuTrain);
    logBalanceTrain       = log(1 + balanceTrain);
    logBalanceToArpuTrain = log(1 + balanceToArpuTrain);

    logArpuTest           = log(1 + arpuTest);
    logBalanceTest        = log(1 + balanceTest);
    logBalanceToArpuTest  = log(1 + balanceToArpuTest);

    % Assemble feature matrices
    featureNames = ["log_monthly_arpu", "tenure_months", "late_payments_capped", ...
                    "days_since_last_payment", "log_outstanding_balance", ...
                    "complaints_count", "is_postpaid", ...
                    "log_balance_to_arpu", "late_payment_rate", ...
                    "any_late_payment", "overdue_60d", "new_customer"];

    Xtrain = [logArpuTrain, tenureTrain, lateCappedTrain, daysTrain, logBalanceTrain, ...
              complaintsTrain, postpaidTrain, logBalanceToArpuTrain, lateRateTrain, ...
              anyLateTrain, overdueTrain, newCustomerTrain];
    Xtest  = [logArpuTest, tenureTest, lateCappedTest, daysTest, logBalanceTest, ...
              complaintsTest, postpaidTest, logBalanceToArpuTest, lateRateTest, ...
              anyLateTest, overdueTest, newCustomerTest];

    numFeatures = numel(featureNames);

    % Step 5: clip continuous columns to the training 1st-99th percentiles
    columnsToClip = ["log_monthly_arpu", "tenure_months", "days_since_last_payment", ...
                     "log_outstanding_balance", "log_balance_to_arpu"];
    for k = 1:numFeatures
        if any(featureNames(k) == columnsToClip)
            lowLimit  = prctile(Xtrain(:, k), 1);
            highLimit = prctile(Xtrain(:, k), 99);

            Xtrain(:, k) = min(max(Xtrain(:, k), lowLimit), highLimit);
            Xtest(:, k)  = min(max(Xtest(:, k), lowLimit), highLimit);
        end
    end

    % Step 6: standardise using training mean and standard deviation
    for k = 1:numFeatures
        columnMean = mean(Xtrain(:, k));
        columnStd  = std(Xtrain(:, k));

        Xtrain(:, k) = (Xtrain(:, k) - columnMean) / columnStd;
        Xtest(:, k)  = (Xtest(:, k) - columnMean) / columnStd;
    end

    % Verify no NaNs and preserved row counts
    if any(isnan(Xtrain(:))) || any(isnan(Xtest(:)))
        error("buildFeatures:nan", "A feature has NaN values.");
    end
    if size(Xtrain, 1) ~= nTrain || size(Xtest, 1) ~= nTest
        error("buildFeatures:rows", "The number of rows changed.");
    end
end

%% predictDefault
% Standardises features using training-set statistics and fits a binomial
% logistic regression model to predict 12-month default probabilities.
% Returns the test predictions and a struct containing the fitted model.
function [pTest, mdl] = predictDefault(Xtrain, yTrain, Xtest, featureNames)
    % Scale features using training statistics only
    featureAverage = mean(Xtrain);
    featureSpread  = std(Xtrain);
    featureSpread(featureSpread == 0) = 1;
    studyScaled = (Xtrain - featureAverage) ./ featureSpread;
    examScaled  = (Xtest  - featureAverage) ./ featureSpread;

    % Fit logistic regression and predict probabilities
    columnNames = cellstr([featureNames, "default"]);
    baselineModel = fitglm(studyScaled, yTrain, ...
        "Distribution", "binomial", ...
        "VarNames", columnNames);

    lrChance = predict(baselineModel, examScaled);
    pTest = lrChance;

    % Pack model and scaling parameters
    mdl = struct();
    mdl.logistic       = baselineModel;
    mdl.featureAverage = featureAverage;
    mdl.featureSpread  = featureSpread;
    mdl.lrChance       = lrChance;
end

%% validateModel
% Evaluates probability quality on the training data using 5-fold
% out-of-fold cross-validation. Computes AUC, Brier score, log loss,
% decile calibration, expected calibration error (ECE), and calibration
% among customers below the 12-month break-even probability (0.2143).
function report = validateModel(Xtrain, yTrain, modelFcn, featureNames)
    numFolds    = 5;
    numGroups   = 10;
    lendCutoff  = 0.2143;   % (APR - cost of funds) / (1 - recovery rate)

    yTrain       = double(yTrain(:));
    numCustomers = numel(yTrain);

    % Step 1: split into 5 stratified folds
    folds = cvpartition(yTrain, "KFold", numFolds);

    % Step 2: compute out-of-fold probabilities
    oofProbs = zeros(numCustomers, 1);
    foldAuc  = zeros(numFolds, 1);

    for fold = 1:numFolds
        fitRows = training(folds, fold);
        valRows = test(folds, fold);

        pVal = modelFcn(Xtrain(fitRows, :), yTrain(fitRows), Xtrain(valRows, :), featureNames);
        pVal = pVal(:);

        oofProbs(valRows) = pVal;

        [~, ~, ~, foldAuc(fold)] = perfcurve(yTrain(valRows), pVal, 1);
        fprintf("Validation fold %d of %d done (AUC %.3f)\n", fold, numFolds, foldAuc(fold));
    end

    % Step 3a: ranking (AUC)
    [~, ~, ~, auc] = perfcurve(yTrain, oofProbs, 1);

    % Step 3b: Brier score and log loss
    brierScore = mean((oofProbs - yTrain) .^ 2);

    safeProbs = min(max(oofProbs, 1e-12), 1 - 1e-12);
    logLoss = -mean(yTrain .* log(safeProbs) + (1 - yTrain) .* log(1 - safeProbs));

    % Step 3c: decile calibration table
    [~, order] = sort(oofProbs);
    groupSize = floor(numCustomers / numGroups);

    groupNumber       = zeros(numGroups, 1);
    numInGroup        = zeros(numGroups, 1);
    meanPredictedProb = zeros(numGroups, 1);
    actualDefaultRate = zeros(numGroups, 1);

    for g = 1:numGroups
        first = (g - 1) * groupSize + 1;
        if g < numGroups
            last = g * groupSize;
        else
            last = numCustomers;
        end
        rowsInGroup = order(first:last);

        groupNumber(g)       = g;
        numInGroup(g)        = numel(rowsInGroup);
        meanPredictedProb(g) = mean(oofProbs(rowsInGroup));
        actualDefaultRate(g) = mean(yTrain(rowsInGroup));
    end

    calibrationTable = table(groupNumber, numInGroup, meanPredictedProb, actualDefaultRate, ...
        'VariableNames', {'Decile', 'NumCustomers', 'MeanPredictedProb', 'ActualDefaultRate'});

    % Step 3d: expected calibration error (ECE)
    ece = 0;
    for g = 1:numGroups
        gap = abs(meanPredictedProb(g) - actualDefaultRate(g));
        ece = ece + (numInGroup(g) / numCustomers) * gap;
    end

    % Step 4: calibration among lendable customers
    lendRows = oofProbs < lendCutoff;
    lendCount = sum(lendRows);
    if lendCount > 0
        lendMeanPredicted = mean(oofProbs(lendRows));
        lendActualRate    = mean(yTrain(lendRows));
    else
        lendMeanPredicted = NaN;
        lendActualRate    = NaN;
    end

    % Step 5: assemble report struct
    report = struct();
    report.numFolds          = numFolds;
    report.auc               = auc;
    report.foldAuc           = foldAuc;
    report.foldAucStd        = std(foldAuc);
    report.brierScore        = brierScore;
    report.logLoss           = logLoss;
    report.ece               = ece;
    report.baseDefaultRate   = mean(yTrain);
    report.meanPredicted     = mean(oofProbs);
    report.calibrationTable  = calibrationTable;
    report.lendCutoff        = lendCutoff;
    report.lendCount         = lendCount;
    report.lendMeanPredicted = lendMeanPredicted;
    report.lendActualRate    = lendActualRate;
    report.oofProbs          = oofProbs;
end

%% chooseOffers
% Selects the most profitable individual loan offer for each test customer
% before applying the capital pool limit. Expected profit is linear in loan
% size, so it evaluates each customer's maximum permitted loan across the
% 6- and 12-month terms and keeps the best positive-profit option.
function candidates = chooseOffers(testTbl, pTest, P)
    % Step 1: validate input sizes
    numCustomers = height(testTbl);
    pTest = pTest(:);

    if numel(pTest) ~= numCustomers
        error("chooseOffers:sizeMismatch", ...
            "pTest has %d values but testTbl has %d customers.", ...
            numel(pTest), numCustomers);
    end

    % Step 2: initialise with no offer for every customer
    loanAmounts = zeros(numCustomers, 1);
    loanTerms   = zeros(numCustomers, 1);

    % Step 3: evaluate each customer
    for i = 1:numCustomers
        arpu = testTbl.monthly_arpu(i);
        p    = pTest(i);

        % Maximum permitted loan, rounded down to whole rands
        maxLoan = floor(min(2 * arpu, P.maxLoanCap));

        if maxLoan >= P.minLoan
            bestProfit = 0;
            bestTerm   = 0;

            for t = 1:numel(P.terms)
                term   = P.terms(t);
                profit = expectedProfit(maxLoan, term, p, P);

                if profit > bestProfit
                    bestProfit = profit;
                    bestTerm   = term;
                end
            end

            if bestTerm > 0
                loanAmounts(i) = maxLoan;
                loanTerms(i)   = bestTerm;
            end
        end
    end

    % Step 4: build candidate offers table
    candidates = table(testTbl.customer_id, pTest, loanAmounts, loanTerms, ...
        'VariableNames', {'customer_id', 'p_i', 'L_i', 'n_i'});
end

%% allocateBudget
% Funds candidate offers within the R1,000,000 capital pool by ranking
% profitable offers by expected profit per rand and funding them in full
% where they fit, skipping offers that exceed the remaining balance. Any
% leftover pool of at least R100 is allocated to the single unfunded
% customer who yields the highest positive expected profit on that amount.
function submission = allocateBudget(candidates, ~, P)
    % Step 1: compute expected profit and profit per rand
    numCustomers = height(candidates);
    L = candidates.L_i;
    n = candidates.n_i;
    p = candidates.p_i;

    profit = expectedProfit(L, n, p, P);

    profitPerRand = zeros(numCustomers, 1);
    for i = 1:numCustomers
        if L(i) > 0
            profitPerRand(i) = profit(i) / L(i);
        end
    end

    % Step 2: initialise allocations and remaining pool
    fundedL   = zeros(numCustomers, 1);
    fundedN   = zeros(numCustomers, 1);
    moneyLeft = P.capitalPool;

    % Step 3: fund offers in descending order of profit per rand
    [~, order] = sort(profitPerRand, "descend");

    for k = 1:numCustomers
        i = order(k);

        if L(i) > 0 && profit(i) > 0
            if L(i) <= moneyLeft
                fundedL(i) = L(i);
                fundedN(i) = n(i);
                moneyLeft  = moneyLeft - L(i);
            end
        end
    end

    % Step 4: allocate any leftover pool to the best remaining customer
    leftoverLoan = floor(moneyLeft);

    if leftoverLoan >= P.minLoan
        bestExtraProfit = 0;
        bestCustomer    = 0;

        for i = 1:numCustomers
            if L(i) > 0 && fundedL(i) == 0
                extraLoan   = min(leftoverLoan, L(i));
                extraProfit = expectedProfit(extraLoan, n(i), p(i), P);

                if extraProfit > bestExtraProfit
                    bestExtraProfit = extraProfit;
                    bestCustomer    = i;
                end
            end
        end

        if bestCustomer > 0
            fundedL(bestCustomer) = min(leftoverLoan, L(bestCustomer));
            fundedN(bestCustomer) = n(bestCustomer);
        end
    end

    % Step 5: build output table
    submission = candidates;
    submission.L_i = fundedL;
    submission.n_i = fundedN;

    % Final pool check
    if sum(submission.L_i) > P.capitalPool
        error("allocateBudget:overPool", ...
            "Total lent R%.2f is over the R%.0f pool.", sum(submission.L_i), P.capitalPool);
    end
end
