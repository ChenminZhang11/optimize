function cong_cost = estimate_congestion_cost(s, solution, params)
    % 简化估计阻塞管理成本
    
    % 提取场景风电偏差
    wind_dev = params.scenarios.epsilon(:, s);
    
    % 计划发电量 (MW)
    Pg_plan_MW = solution.Pg_plan / params.tau;
    
    % 实际发电向量
    Pg_actual = Pg_plan_MW;
    Pg_actual(params.wind_idx) = Pg_actual(params.wind_idx) + wind_dev;
    
    % 简化计算线路潮流
    line_flow = params.GSF_matrix * Pg_actual;
    
    % 检查越限
    line_limit = params.line_limit;
    violations = max(0, abs(line_flow) - line_limit);
    
    % 如果有越限，计算调整成本
    if sum(violations) > 0
        % 平均调整成本
        avg_adjust_cost = mean(params.lambda_i(params.thermal_idx)) * params.c_up_coef;
        cong_cost = avg_adjust_cost * sum(violations) * params.tau;
    else
        cong_cost = 0;
    end
end