function total_cost = calculate_expected_cost(solution, params)
    % 计算总期望成本
    
    % 1. 确定性成本
    det_cost = calculate_deterministic_cost(solution, params);
    
    % 2. 期望随机成本
    exp_cost = calculate_expected_stochastic_cost(solution, params);
    
    total_cost = det_cost + exp_cost;
end

function det_cost = calculate_deterministic_cost(solution, params)
    % 计算确定性成本部分
    
    % 1. 计划购电成本
    Pg_plan = solution.Pg_plan;
    lambda_i = params.lambda_i;
    plan_purchase_cost = sum(lambda_i .* Pg_plan);
    
    % 2. 固定输电成本分摊
    total_trade = solution.total_trade;
    fixed_trans_cost = params.gamma * total_trade;
    
    det_cost = plan_purchase_cost + fixed_trans_cost;
end

function exp_cost = calculate_expected_stochastic_cost(solution, params)
    % 计算期望随机成本
    
    S = params.S;
    scenarios = params.scenarios;
    
    scenario_costs = zeros(S, 1);
    
    % 串行计算各场景成本
    for s = 1:S
        scenario_costs(s) = calculate_scenario_cost(s, solution, params);
    end
    
    % 期望成本 = ∑(概率 × 场景成本)
    exp_cost = sum(scenarios.prob .* scenario_costs);
end