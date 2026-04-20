function solution = decode_solution(x, params)
    % 解码粒子位置为完整的交易方案
    
    N_G = params.N_G;
    
    % 初始化交易矩阵
    A = zeros(N_G, N_G);
    
    % 独立变量索引映射
    idx = 1;
    for i = 2:N_G
        for j = 1:i-1
            A(i,j) = x(idx);  % 下三角
            A(j,i) = -x(idx); % 上三角 (反对称)
            idx = idx + 1;
        end
    end
    
    % 计算各机组计划出力
    Pg_plan = params.Pg0 + sum(A, 2);  % 行求和为净购入量
    
    % 存储到solution结构
    solution.A = A;
    solution.Pg_plan = Pg_plan;
    solution.total_trade = sum(abs(A(:))) / 2;  % 总交易量
end

function penalty = check_constraints(solution, params)
    % 检查约束并返回惩罚值
    
    penalty = 0;
    M = params.M;  % 大惩罚系数
    
    A = solution.A;
    Pg_plan = solution.Pg_plan;
    N_G = params.N_G;
    
    % 1. 检查反对称性
    for i = 1:N_G
        for j = i+1:N_G
            if abs(A(i,j) + A(j,i)) > 1e-6
                penalty = penalty + M * abs(A(i,j) + A(j,i));
            end
        end
    end
    
    % 2. 检查交易量限制
    trade_violation = max(0, abs(A(:)) - params.A_max);
    penalty = penalty + M * sum(trade_violation);
    
    % 3. 检查计划出力上下限
    Pg_min = params.Pg_min;
    Pg_max = params.Pg_max;
    
    lower_viol = max(0, Pg_min - Pg_plan);
    upper_viol = max(0, Pg_plan - Pg_max);
    
    penalty = penalty + M * (sum(lower_viol) + sum(upper_viol));
end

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
    
    % 并行计算各场景成本
    parfor s = 1:S
        scenario_costs(s) = calculate_scenario_cost(s, solution, params);
    end
    
    % 期望成本 = ∑(概率 × 场景成本)
    exp_cost = sum(scenarios.prob .* scenario_costs);
end

function scenario_cost = calculate_scenario_cost(s, solution, params)
    % 计算单个场景的总成本
    
    % 提取场景数据
    wind_dev = params.scenarios.epsilon(:, s);  % 风电出力偏差
    prob = params.scenarios.prob(s);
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
    [cong_cost, ~] = solve_redispatch_problem(s, solution, params);
    
    % 场景总成本
    scenario_cost = balance_cost + loss_cost + cong_cost;
end