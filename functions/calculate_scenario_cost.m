function scenario_cost = calculate_scenario_cost(s, solution, params)
    % 计算单个场景的总成本
    
    % 提取场景数据
    wind_dev = params.scenarios.epsilon(:, s);  % 风电出力偏差
    total_wind_dev = params.scenarios.total_dev(s);
    
    % 1. 实时平衡成本
    if total_wind_dev < 0  % 缺额
        balance_cost = params.lambda_rt_plus * abs(total_wind_dev);
    else  % 过剩
        balance_cost = -params.lambda_rt_minus * total_wind_dev;  % 负成本
    end
    
    % 2. 网损增量成本
    loss_cost = calculate_scenario_loss_cost(s, solution, params);
    
    % 3. 阻塞管理成本
    cong_cost = estimate_congestion_cost(s, solution, params);
    
    % 场景总成本
    scenario_cost = balance_cost + loss_cost + cong_cost;
end