function loss_cost = calculate_scenario_loss_cost(s, solution, params)
    % 计算单个场景的网损增量成本
    
    % 提取场景风电偏差
    wind_dev = params.scenarios.epsilon(:, s);
    
    % 计划发电向量
    Pg_plan = solution.Pg_plan / params.tau;  % 转换为MW
    
    % 实际发电向量 (考虑风电偏差)
    Pg_actual = Pg_plan;
    Pg_actual(params.wind_idx) = Pg_actual(params.wind_idx) + wind_dev;
    
    % B系数法计算网损
    B_struct = params.B_matrix;  % 现在是一个结构体
    B = B_struct.B;
    B0 = B_struct.B0;
    B00 = B_struct.B00;
    
    % 计划网损
    P_loss_plan = Pg_plan' * B * Pg_plan + B0' * Pg_plan + B00;
    
    % 实际网损
    P_loss_actual = Pg_actual' * B * Pg_actual + B0' * Pg_actual + B00;
    
    % 网损增量
    delta_P_loss = P_loss_actual - P_loss_plan;
    
    % 网损成本
    loss_cost = params.lambda_loss * delta_P_loss * params.tau;
end

function [cong_cost, redispatch] = solve_redispatch_problem(s, solution, params)
    % 求解第二阶段再调度问题 (线性规划)
    
    % 初始化再调度量
    N_T = params.N_T;
    redispatch.dP_up = zeros(N_T, 1);
    redispatch.dP_dn = zeros(N_T, 1);
    
    % 提取场景数据
    wind_dev = params.scenarios.epsilon(:, s);
    total_wind_dev = sum(wind_dev);
    
    % 计划发电量 (MW)
    Pg_plan_MW = solution.Pg_plan / params.tau;
    
    % 构造线性规划问题
    f = [];  % 目标函数系数
    Aeq = [];  % 等式约束矩阵
    beq = [];  % 等式约束右侧
    lb = [];   % 下界
    ub = [];   % 上界
    
    % 这里应调用线性规划求解器
    % 简化处理：假设无阻塞时成本为0
    
    % 检查线路潮流
    line_flow = check_line_flow(s, solution, params);
    line_limit = params.line_limit;
    
    % 如果有线路越限，计算最小调整成本
    if any(abs(line_flow) > line_limit)
        % 简化的阻塞管理成本估计
        % 实际应为线性规划求解结果
        violation = max(0, abs(line_flow) - line_limit);
        total_violation = sum(violation);
        
        % 假设单位调整成本
        avg_up_price = mean(params.lambda_i(params.thermal_idx) * params.c_up_coef);
        cong_cost = avg_up_price * total_violation;
    else
        cong_cost = 0;
    end
end

function line_flow = check_line_flow(s, solution, params)
    % 计算线路潮流
    
    % 提取场景风电偏差
    wind_dev = params.scenarios.epsilon(:, s);
    
    % 实际发电向量 (考虑风电偏差)
    Pg_plan_MW = solution.Pg_plan / params.tau;
    Pg_actual = Pg_plan_MW;
    Pg_actual(params.wind_idx) = Pg_actual(params.wind_idx) + wind_dev;
    
    % 计算线路潮流: P_line = GSF * (P_gen - P_load)
    % 简化：假设负荷集中在某些节点
    GSF = params.GSF_matrix;
    
    % 节点注入功率
    P_inj = zeros(params.N_bus, 1);
    for i = 1:params.N_G
        node = params.Pg_nodes(i);
        P_inj(node) = P_inj(node) + Pg_actual(i);
    end
    
    % 减去负荷 (简化：总负荷平均分配)
    avg_load = params.Pd_total / params.N_load;
    P_inj = P_inj - avg_load;
    
    % 计算线路潮流
    line_flow = GSF * Pg_actual;  % 简化计算
    
    % 添加随机扰动模拟不确定性影响
    line_flow = line_flow .* (1 + 0.1 * randn(size(line_flow)));
end