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