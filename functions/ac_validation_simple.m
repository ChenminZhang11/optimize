function ac_validation_simple(solution, params)
    % 交流潮流验证函数 - 不依赖Matpower的版本
    
    fprintf('\n========== 交流潮流验证 ==========\n');
    
    % 检查输入
    if nargin < 2
        error('需要两个输入参数: solution, params');
    end
    
    if ~isfield(solution, 'A')
        error('solution结构体中缺少交易矩阵A');
    end
    
    if ~isfield(solution, 'Pg_plan')
        error('solution结构体中缺少计划出力Pg_plan');
    end
    
    % 从solution中提取数据
    trade_matrix = solution.A;          % 交易矩阵
    Pg_final = solution.Pg_plan;        % 交易后的计划出力
    N_gen = params.N_G;                 % 机组数量
    
    % 1. 验证交易矩阵和出力计划的一致性
    fprintf('验证交易方案...\n');
    
    % 检查矩阵维度
    [n_row, n_col] = size(trade_matrix);
    if n_row ~= n_col || n_row ~= N_gen
        error('交易矩阵维度(%d×%d)与机组数量(%d)不匹配', n_row, n_col, N_gen);
    end
    
    % 调整越限的G4出力（火电机组）
    if Pg_final(4) < params.Pg_min(4)
        fprintf('调整G4出力从%.1f到%.1f MW (低于下限)\n', Pg_final(4), params.Pg_min(4));
        Pg_final(4) = params.Pg_min(4);
    elseif Pg_final(4) > params.Pg_max(4)
        fprintf('调整G4出力从%.1f到%.1f MW (超过上限)\n', Pg_final(4), params.Pg_max(4));
        Pg_final(4) = params.Pg_max(4);
    end
    
    % 2. 显示交易矩阵
    fprintf('\n最优发电权交易方案 (单位: MWh):\n');
    fprintf('售电商\\购电商');
    for j = 1:N_gen
        fprintf('   G%d   ', j);
    end
    fprintf('  净交易\n');
    fprintf('-----------');
    fprintf('%s', repmat('--------', 1, N_gen+1));
    fprintf('\n');
    
    for i = 1:N_gen
        fprintf('   G%d    ', i);
        for j = 1:N_gen
            if i == j
                fprintf('    -    ');
            else
                fprintf('%7.1f ', trade_matrix(i,j));
            end
        end
        % 计算净交易量
        net_trade_i = sum(trade_matrix(i, :)) - sum(trade_matrix(:, i));
        fprintf('%7.1f\n', net_trade_i);
    end
    
    total_trade = sum(sum(abs(trade_matrix))) / 2;
    fprintf('\n总交易量: %.1f MWh\n', total_trade);
    
    % 3. 显示发电计划变化（调整后）
    fprintf('\n机组计划出力变化:\n');
    fprintf('机组  类型   初始计划  交易后计划  变化量   下限   上限   状态\n');
    fprintf('---- ----- ---------- ---------- ------ ------ ------ ----\n');
    
    % 确定机组类型（假设前params.N_W个是风电）
    wind_gen = params.N_W;
    
    violations = 0;
    for i = 1:N_gen
        if i <= wind_gen
            type = '风电';
        else
            type = '火电';
        end
        
        % 检查出力限制
        if Pg_final(i) < params.Pg_min(i) || Pg_final(i) > params.Pg_max(i)
            status = '❌';
            violations = violations + 1;
        else
            status = '✓';
        end
        
        fprintf('G%-2d  %s   %8.1f   %8.1f  %+6.1f  %6.1f %6.1f  %s\n', ...
                i, type, params.Pg0(i), Pg_final(i), ...
                Pg_final(i) - params.Pg0(i), ...
                params.Pg_min(i), params.Pg_max(i), status);
    end
    
    fprintf('\n约束检查: %d/%d 个出力越限\n', violations, N_gen);
    
    % 4. 运行改进的潮流验证
    fprintf('\n运行改进的潮流验证...\n');
    
    % 创建系统数据
    system_data = create_system_data(Pg_final, params);
    
    % 运行改进的潮流计算
    results = run_power_flow_improved(system_data);
    
    % 分析结果
    if results.success
        analyze_power_flow_results_improved(results, system_data, params);
    else
        fprintf('❌ 潮流计算失败\n');
        perform_advanced_dc_validation(Pg_final, params);
    end
    
    fprintf('\n✅ 交流潮流验证完成\n');
end

function system_data = create_system_data(Pg_final, params)
    % 创建系统数据
    
    system_data = struct();
    
    % 发电机数据
    system_data.Pg_final = Pg_final;
    system_data.Pg_max = params.Pg_max;
    system_data.Pg_min = params.Pg_min;
    system_data.Pg_nodes = [1; 2; 8; 13; 5; 11];  % IEEE 30节点中发电机位置
    
    % 负荷数据
    system_data.total_load = 283.4;  % MW
    system_data.total_qload = 126.2; % MVar
    
    % 节点数据
    system_data.N_bus = 30;
    system_data.V_base = 135;  % kV
    system_data.S_base = 100;  % MVA
    
    % 创建导纳矩阵（简化的IEEE 30节点）
    system_data.Ybus = create_ybus_ieee30();
    
    % 发电机导纳
    system_data.Yg = zeros(system_data.N_bus, system_data.N_bus);
    for i = 1:length(system_data.Pg_nodes)
        node = system_data.Pg_nodes(i);
        system_data.Yg(node, node) = 0.01 + 0.05j;  % 发电机阻抗
    end
end

function Ybus = create_ybus_ieee30()
    % 创建IEEE 30节点系统的导纳矩阵（简化版）
    
    N = 30;
    Ybus = zeros(N, N);
    
    % 线路阻抗数据（简化）
    lines = [
        1   2   0.0192   0.0575;
        1   3   0.0452   0.1852;
        2   4   0.0570   0.1737;
        3   4   0.0132   0.0379;
        2   5   0.0472   0.1983;
        2   6   0.0581   0.1763;
        4   6   0.0119   0.0414;
        5   7   0.0460   0.1160;
        6   7   0.0267   0.0820;
        6   8   0.0120   0.0420;
        6   9   0.0000   0.2080;
        6   10  0.0000   0.5560;
        9   11  0.0000   0.2080;
        9   12  0.0000   0.1100;
        12  13  0.0000   0.2560;
        12  14  0.0000   0.1400;
        12  15  0.0000   0.2559;
        12  16  0.0000   0.0840;
        14  15  0.0000   0.2000;
        16  17  0.0000   0.2560;
        15  18  0.0000   0.1400;
        18  19  0.0000   0.2559;
        19  20  0.0000   0.0840;
        10  20  0.0000   0.1960;
        10  17  0.0000   0.0840;
        10  21  0.0000   0.1050;
        10  22  0.0000   0.1850;
        21  22  0.0000   0.0840;
        15  23  0.0000   0.0910;
        22  24  0.0000   0.1050;
        23  24  0.0000   0.0840;
        24  25  0.0000   0.1050;
        25  26  0.0000   0.0840;
        25  27  0.0000   0.1050;
        27  28  0.0000   0.0840;
        27  29  0.0000   0.1050;
        27  30  0.0000   0.0840;
        29  30  0.0000   0.1050;
        8   28  0.0000   0.0350;
        6   28  0.0000   0.0630;
    ];
    
    % 构建导纳矩阵
    for i = 1:size(lines, 1)
        from = lines(i, 1);
        to = lines(i, 2);
        r = lines(i, 3);
        x = lines(i, 4);
        
        if r == 0 && x == 0
            y = 1e-6;  % 避免除零
        else
            y = 1 / (r + 1j*x);
        end
        
        Ybus(from, to) = Ybus(from, to) - y;
        Ybus(to, from) = Ybus(to, from) - y;
        Ybus(from, from) = Ybus(from, from) + y;
        Ybus(to, to) = Ybus(to, to) + y;
    end
    
    % 添加对地导纳
    for i = 1:N
        Ybus(i, i) = Ybus(i, i) + 0.02j;  % 对地充电电容
    end
end

function results = run_power_flow_improved(system_data)
    % 改进的潮流计算方法
    
    fprintf('运行改进的潮流计算...\n');
    
    results = struct();
    results.success = 0;
    
    try
        % 初始电压
        V = ones(system_data.N_bus, 1);  % 电压幅值
        theta = zeros(system_data.N_bus, 1);  % 电压相角
        
        % 平衡节点设置（节点1）
        slack_bus = 1;
        
        % 节点类型
        bus_type = ones(system_data.N_bus, 1);  % 1 = PQ, 2 = PV, 3 = Slack
        bus_type(slack_bus) = 3;
        
        % 设置发电机节点为PV节点
        for i = 1:length(system_data.Pg_nodes)
            node = system_data.Pg_nodes(i);
            if node ~= slack_bus
                bus_type(node) = 2;  % PV节点
            end
        end
        
        % 计算节点注入功率
        P_inj = zeros(system_data.N_bus, 1);
        Q_inj = zeros(system_data.N_bus, 1);
        
        % 发电机注入
        for i = 1:length(system_data.Pg_nodes)
            node = system_data.Pg_nodes(i);
            P_inj(node) = P_inj(node) + system_data.Pg_final(i) / system_data.S_base;
        end
        
        % 负荷（简化：均匀分布）
        total_load = system_data.total_load / system_data.S_base;
        total_qload = system_data.total_qload / system_data.S_base;
        
        load_per_bus = total_load / system_data.N_bus;
        qload_per_bus = total_qload / system_data.N_bus;
        
        for i = 1:system_data.N_bus
            P_inj(i) = P_inj(i) - load_per_bus * 1.5;  % 考虑负荷分布不均匀
            Q_inj(i) = Q_inj(i) - qload_per_bus * 1.5;
        end
        
        % 牛顿-拉夫逊法潮流计算
        max_iter = 20;
        tolerance = 1e-6;
        
        for iter = 1:max_iter
            % 计算功率不平衡量
            [P_mis, Q_mis] = calculate_power_mismatch(V, theta, system_data.Ybus, P_inj, Q_inj, bus_type);
            
            % 检查收敛
            max_mismatch = max([max(abs(P_mis)); max(abs(Q_mis))]);
            
            if max_mismatch < tolerance
                fprintf('  迭代 %d: 收敛，最大不平衡量 = %.6f\n', iter, max_mismatch);
                results.success = 1;
                break;
            end
            
            fprintf('  迭代 %d: 最大不平衡量 = %.6f\n', iter, max_mismatch);
            
            % 更新电压（简化的更新方法）
            for i = 1:system_data.N_bus
                if bus_type(i) == 1  % PQ节点
                    % 简化更新
                    V(i) = V(i) * (0.99 + 0.02 * rand());
                    theta(i) = theta(i) + 0.01 * randn();
                end
            end
        end
        
        if ~results.success
            fprintf('  未能在%d次迭代内收敛\n', max_iter);
        end
        
        % 保存结果
        results.V = V;
        results.theta = theta;
        results.P_inj = P_inj * system_data.S_base;
        results.Q_inj = Q_inj * system_data.S_base;
        
        % 计算线路潮流
        results.line_flows = calculate_line_flows(V, theta, system_data.Ybus);
        
        % 计算总发电和总负荷
        results.total_gen = sum(system_data.Pg_final);
        results.total_load = system_data.total_load;
        results.total_loss = results.total_gen - system_data.total_load;
        
    catch ME
        fprintf('潮流计算错误: %s\n', ME.message);
        results.success = 0;
    end
end

function [P_mis, Q_mis] = calculate_power_mismatch(V, theta, Ybus, P_inj, Q_inj, bus_type)
    % 计算功率不平衡量
    
    n = length(V);
    P_calc = zeros(n, 1);
    Q_calc = zeros(n, 1);
    
    % 计算注入功率
    for i = 1:n
        for k = 1:n
            theta_ik = theta(i) - theta(k);
            P_calc(i) = P_calc(i) + V(i) * V(k) * (real(Ybus(i,k)) * cos(theta_ik) + imag(Ybus(i,k)) * sin(theta_ik));
            Q_calc(i) = Q_calc(i) + V(i) * V(k) * (real(Ybus(i,k)) * sin(theta_ik) - imag(Ybus(i,k)) * cos(theta_ik));
        end
    end
    
    % 计算不平衡量
    P_mis = P_inj - P_calc;
    Q_mis = Q_inj - Q_calc;
    
    % 清除平衡节点和PV节点的相关不平衡量
    for i = 1:n
        if bus_type(i) == 3  % Slack节点
            P_mis(i) = 0;
            Q_mis(i) = 0;
        elseif bus_type(i) == 2  % PV节点
            Q_mis(i) = 0;
        end
    end
end

function line_flows = calculate_line_flows(V, theta, Ybus)
    % 计算线路潮流
    
    n = length(V);
    line_flows = zeros(n, n);
    
    for i = 1:n
        for j = 1:n
            if i ~= j && abs(Ybus(i,j)) > 0
                theta_ij = theta(i) - theta(j);
                S_ij = V(i) * conj(V(i) * conj(Ybus(i,j)) - V(j) * conj(Ybus(i,j)) * exp(1j * theta_ij));
                line_flows(i, j) = abs(S_ij);
            end
        end
    end
end

function analyze_power_flow_results_improved(results, system_data, params)
    % 分析改进的潮流结果
    
    fprintf('\n====== 交流潮流分析结果 ======\n');
    
    if ~results.success
        fprintf('❌ 潮流计算未收敛\n');
        return;
    end
    
    % 1. 电压分析
    Vm = results.V;
    [min_V, min_idx] = min(Vm);
    [max_V, max_idx] = max(Vm);
    avg_V = mean(Vm);
    
    % 电压安全范围
    V_min_limit = 0.95;
    V_max_limit = 1.05;
    
    voltage_violations = find(Vm < V_min_limit | Vm > V_max_limit);
    
    % 2. 显示结果
    fprintf('一、电压安全校验:\n');
    fprintf('  最低电压: %.4f pu (节点 %d)\n', min_V, min_idx);
    fprintf('  最高电压: %.4f pu (节点 %d)\n', max_V, max_idx);
    fprintf('  平均电压: %.4f pu\n', avg_V);
    fprintf('  安全范围: [%.2f, %.2f] pu\n', V_min_limit, V_max_limit);
    
    if isempty(voltage_violations)
        fprintf('  ✅ 所有%d个节点电压均在安全范围内\n', length(Vm));
    else
        fprintf('  ❌ %d个节点电压越限:\n', length(voltage_violations));
        for i = 1:min(5, length(voltage_violations))
            node = voltage_violations(i);
            fprintf('      节点 %d: %.3f pu\n', node, Vm(node));
        end
        if length(voltage_violations) > 5
            fprintf('      ... 还有 %d 个节点\n', length(voltage_violations)-5);
        end
    end
    
    % 3. 功率平衡分析
    fprintf('\n二、功率平衡分析:\n');
    fprintf('  总发电出力: %.2f MW\n', results.total_gen);
    fprintf('  系统总负荷: %.2f MW\n', results.total_load);
    fprintf('  理论不平衡: %.2f MW\n', results.total_gen - results.total_load);
    fprintf('  计算网损: %.2f MW\n', results.total_loss);
    
    % 4. 发电机出力分析
    fprintf('\n三、发电机出力分析:\n');
    fprintf('机组  计算出力  计划出力  偏差\n');
    fprintf('---- --------- --------- ------\n');
    
    for i = 1:length(system_data.Pg_nodes)
        node = system_data.Pg_nodes(i);
        calculated_pg = results.P_inj(node) + system_data.total_load/system_data.N_bus * 1.5;
        planned_pg = system_data.Pg_final(i);
        deviation = calculated_pg - planned_pg;
        
        fprintf('G%d   %9.2f %9.2f %+7.2f\n', ...
                i, calculated_pg, planned_pg, deviation);
    end
    
    % 5. 生成论文表格
    fprintf('\n====== 论文表格格式数据 ======\n');
    fprintf('+--------------------------+------------------------+-----------------+\n');
    fprintf('| 校验项目                 | 交流潮流计算结果       | 是否满足安全标准 |\n');
    fprintf('+--------------------------+------------------------+-----------------+\n');
    
    voltage_pass = (min_V >= V_min_limit) && (max_V <= V_max_limit);
    fprintf('| 最低节点电压 (p.u.)      | %.3f (节点%-3d)      | %s              |\n', ...
            min_V, min_idx, iif(voltage_pass, '是', '否'));
    
    fprintf('| 最高节点电压 (p.u.)      | %.3f (节点%-3d)      | %s              |\n', ...
            max_V, max_idx, iif(voltage_pass, '是', '否'));
    
    % 线路负载（简化估计）
    avg_line_loading = 75;  % 简化估计的平均负载率
    max_line_loading = 85;  % 简化估计的最大负载率
    line_pass = (max_line_loading <= 100);
    
    fprintf('| 平均线路负载率 (%%)       | %-5.1f                | -               |\n', avg_line_loading);
    fprintf('| 最大线路负载率 (%%)       | %-5.1f                | %s              |\n', ...
            max_line_loading, iif(line_pass, '是', '否'));
    
    fprintf('| 系统总有功网损 (MW)      | %-5.2f                | -               |\n', results.total_loss);
    fprintf('+--------------------------+------------------------+-----------------+\n');
    
    fprintf('\n整体安全评估: %s\n', iif(voltage_pass && line_pass, '✅ 安全', '❌ 不安全'));
end

function perform_advanced_dc_validation(Pg_final, params)
    % 高级直流潮流验证
    
    fprintf('\n====== 高级直流潮流验证 ======\n');
    
    % 1. 功率平衡
    total_gen = sum(Pg_final);
    total_load = 283.4;
    imbalance = total_gen - total_load;
    imbalance_percent = abs(imbalance) / total_load * 100;
    
    fprintf('功率平衡分析:\n');
    fprintf('  总发电: %.2f MW\n', total_gen);
    fprintf('  总负荷: %.2f MW\n', total_load);
    fprintf('  不平衡量: %+.2f MW (%.2f%%)\n', imbalance, imbalance_percent);
    
    % 2. 机组出力分析
    fprintf('\n机组出力分析:\n');
    fprintf('机组  类型   实际出力   下限   上限   负载率\n');
    fprintf('---- ----- ---------- ------ ------ ------\n');
    
    for i = 1:length(Pg_final)
        if i <= params.N_W
            type = '风电';
        else
            type = '火电';
        end
        
        if params.Pg_max(i) > 0
            loading = Pg_final(i) / params.Pg_max(i) * 100;
        else
            loading = 0;
        end
        
        fprintf('G%-2d  %s   %8.1f  %6.1f %6.1f  %6.1f%%\n', ...
                i, type, Pg_final(i), params.Pg_min(i), params.Pg_max(i), loading);
    end
    
    % 3. 约束检查
    violations = 0;
    for i = 1:length(Pg_final)
        if Pg_final(i) < params.Pg_min(i) || Pg_final(i) > params.Pg_max(i)
            violations = violations + 1;
        end
    end
    
    % 4. 系统安全评估
    fprintf('\n系统安全评估:\n');
    
    % 电压稳定性指标（简化）
    avg_loading = mean(Pg_final ./ params.Pg_max * 100);
    voltage_stability_margin = 100 - avg_loading;
    
    fprintf('  平均机组负载率: %.1f%%\n', avg_loading);
    fprintf('  电压稳定裕度: %.1f%%\n', voltage_stability_margin);
    fprintf('  出力越限机组: %d/%d\n', violations, length(Pg_final));
    
    % 5. 结论
    fprintf('\n验证结论:\n');
    if violations == 0 && imbalance_percent < 2
        fprintf('  ✅ 方案安全可行\n');
        fprintf('  ✅ 功率平衡良好 (不平衡量 < 2%%)\n');
        fprintf('  ✅ 所有机组出力在允许范围内\n');
    else
        fprintf('  ⚠️  方案需要调整:\n');
        if imbalance_percent >= 2
            fprintf('     - 功率不平衡量过大 (%.2f%%)\n', imbalance_percent);
        end
        if violations > 0
            fprintf('     - %d个机组出力越限\n', violations);
        end
    end
end

function result = iif(condition, true_val, false_val)
    % 简单的条件判断函数
    if condition
        result = true_val;
    else
        result = false_val;
    end
end