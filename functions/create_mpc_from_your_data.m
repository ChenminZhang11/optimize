function mpc = create_mpc_from_your_data(A_optimal, params)
    % 基于您的系统数据创建MATPOWER数据结构
    
    fprintf('创建MATPOWER数据结构...\n');
    
    % 获取您的系统数据
    [system_data, cost_data] = load_ieee30_system();
    
    % 添加缺失的字段
    if ~isfield(system_data, 'baseMVA')
        system_data.baseMVA = 100;
    end
    
    % 基本参数
    mpc.version = '2';
    mpc.baseMVA = system_data.baseMVA;
    
    % 1. 计算交易后机组出力
    tau = params.tau;  % 4小时
    net_trade = sum(A_optimal, 2);  % 净交易量 (MWh)
    dP_trade = net_trade / tau;     % 功率调整 (MW)
    Pg_plan = system_data.Pg0 + dP_trade;
    
    % 限制在出力范围内
    for i = 1:length(Pg_plan)
        if Pg_plan(i) < system_data.Pg_min(i)
            Pg_plan(i) = system_data.Pg_min(i);
        elseif Pg_plan(i) > system_data.Pg_max(i)
            Pg_plan(i) = system_data.Pg_max(i);
        end
    end
    
    fprintf('交易后机组出力 (MW):\n');
    for i = 1:length(Pg_plan)
        fprintf('  G%d (节点%d): %.1f\n', i, system_data.Pg_nodes(i), Pg_plan(i));
    end
    
    % 2. 创建节点数据 (30x13)
    mpc.bus = create_bus_data_fixed(system_data);
    
    % 3. 创建发电机数据 (6x13)
    mpc.gen = create_gen_data_fixed(system_data, Pg_plan);
    
    % 4. 创建支路数据 (Nx13)
    mpc.branch = create_branch_data_fixed(system_data);
    
    fprintf('数据结构创建完成:\n');
    fprintf('  节点数据: %d x %d\n', size(mpc.bus, 1), size(mpc.bus, 2));
    fprintf('  发电机数据: %d x %d\n', size(mpc.gen, 1), size(mpc.gen, 2));
    fprintf('  支路数据: %d x %d\n', size(mpc.branch, 1), size(mpc.branch, 2));
end

function bus_data = create_bus_data_fixed(system_data)
    % 创建节点数据 (13列固定)
    
    % 创建30x13的矩阵
    bus_data = zeros(30, 13);
    
    % 设置所有节点
    for i = 1:30
        bus_data(i, :) = [
            i,       % 1. bus_i
            1,       % 2. type (1=PQ节点)
            0,       % 3. Pd
            0,       % 4. Qd
            0,       % 5. Gs
            0,       % 6. Bs
            1,       % 7. area
            1.0,     % 8. Vm
            0,       % 9. Va
            135,     % 10. baseKV
            1,       % 11. zone
            1.05,    % 12. Vmax
            0.95     % 13. Vmin
        ];
    end
    
    % 设置负荷节点（简化）
    load_buses = [2, 3, 4, 5, 7, 8, 10, 12, 14, 15, 16, 17, 18, 19, ...
                  20, 21, 23, 24, 26, 29, 30];
    
    total_load_mw = system_data.Pd_total;
    total_load_mvar = total_load_mw * 0.45;
    
    % 分配负荷
    for i = 1:length(load_buses)
        bus_idx = load_buses(i);
        % 平均分配
        bus_data(bus_idx, 3) = total_load_mw / length(load_buses);   % Pd
        bus_data(bus_idx, 4) = total_load_mvar / length(load_buses); % Qd
    end
    
    % 设置发电机节点类型
    gen_nodes = system_data.Pg_nodes;
    for i = 1:length(gen_nodes)
        node_idx = gen_nodes(i);
        if node_idx == 1
            bus_data(node_idx, 2) = 3;  % 平衡节点
        else
            bus_data(node_idx, 2) = 2;  % PV节点
        end
    end
end

function gen_data = create_gen_data_fixed(system_data, Pg_plan)
    % 创建发电机数据 (13列固定)
    
    n_gen = length(Pg_plan);
    gen_data = zeros(n_gen, 13);
    
    for i = 1:n_gen
        % 完整的13列
        gen_data(i, :) = [
            system_data.Pg_nodes(i),          % 1. bus
            Pg_plan(i),                       % 2. Pg
            0,                                % 3. Qg
            system_data.Pg_max(i) * 0.6,      % 4. Qmax
            -system_data.Pg_max(i) * 0.6,     % 5. Qmin
            1.0,                              % 6. Vg
            system_data.baseMVA,              % 7. mBase
            1,                                % 8. status
            system_data.Pg_max(i),            % 9. Pmax
            system_data.Pg_min(i),            % 10. Pmin
            0, 
            0, 
            0                           % 11-13. 成本系数
        ];
    end
end

function branch_data = create_branch_data_fixed(system_data)
    % 创建支路数据 (13列固定)
    
    n_lines = length(system_data.line_from);
    branch_data = zeros(n_lines, 13);
    
    for i = 1:n_lines
        branch_data(i, :) = [
            system_data.line_from(i),  % 1. fbus
            system_data.line_to(i),    % 2. tbus
            0.02,                      % 3. r
            0.06,                      % 4. x
            0.04,                      % 5. b
            system_data.line_limit(i), % 6. rateA
            system_data.line_limit(i), % 7. rateB
            system_data.line_limit(i), % 8. rateC
            0,                         % 9. ratio
            0,                         % 10. angle
            1,                         % 11. status
            -360,                      % 12. angmin
            360                        % 13. angmax
        ];
    end
end