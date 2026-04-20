function [system_data, cost_data] = load_ieee30_system()
    % 加载IEEE-30节点系统数据
    
    % 系统拓扑参数
    system_data.N_bus = 30;      % 节点数
    system_data.N_line = 41;     % 线路数
    system_data.N_load = 21;     % 负荷节点数
    
    % 机组参数 (基于IEEE-30改造)
    % 机组：G1(火), G2(风), G3(火), G4(火), G5(风), G6(风)
    system_data.Pg_min = [50;  0; 10; 12;  0;  0];   % 最小出力(MW)
    system_data.Pg_max = [200; 80; 55; 40; 50; 30];  % 最大出力(MW)
    system_data.Pg0 = [120; 48; 35; 25; 30; 18];     % 初始计划出力(MW)
    system_data.Pg_nodes = [1; 2; 8; 13; 5; 11];     % 机组所在节点
    
    % 负荷数据 (高峰时段)
    system_data.Pd_total = 283.4;  % 总负荷(MW)
    system_data.Qd_total = 126.2;  % 总无功(MVar)
    
    % 线路参数 (关键线路)
    system_data.line_from = [1; 2; 1; 3; 2; 4; 3; 4; 2; 5; 2; 6; 4; 6; 5; 7; 6; 7; 6; 8; 6; 9; 6; 10; 9; 11];
    system_data.line_to =   [2; 3; 4; 4; 5; 6; 7; 8; 9; 10; 11; 12; 13; 14; 15; 16; 17; 18; 19; 20; 21; 22; 23; 24; 25; 26];
    system_data.line_limit = [130; 65; 130; 70; 65; 130; 65; 70; 32; 65; 32; 16; 65; 16; 16; 16; 16; 8; 8; 16; 8; 16; 8; 8; 8; 8]; % MW
    
    % 成本参数
    cost_data.lambda_i = [350; 320; 380; 400; 310; 300];  % 上网电价(元/MWh)
    cost_data.lambda_rt_plus = 450;  % 实时平衡购电价格(元/MWh)
    cost_data.lambda_rt_minus = 250; % 实时平衡售电价格(元/MWh)
    cost_data.gamma = 5;             % 固定输电成本系数(元/MWh)
    cost_data.lambda_loss = 400;     % 网损电价(元/MWh)
    
    % 阻塞管理报价系数
    cost_data.c_up_coef = 1.2;       % 上调报价系数
    cost_data.c_dn_coef = 0.8;       % 下调报价系数
    
    % 机组再调度限制
    cost_data.dP_up_max = 0.3 * system_data.Pg_max;  % 最大上调容量(30% of Pmax)
    cost_data.dP_dn_max = 0.3 * system_data.Pg_max;  % 最大下调容量(30% of Pmax)
    
    % 交易量限制
    cost_data.A_max = 50;  % 最大单笔交易量(MWh)
    
    fprintf('IEEE-30系统数据加载完成\n');
    fprintf('总负荷: %.1f MW, 机组总数: %d (风电: %d, 火电: %d)\n', ...
            system_data.Pd_total, length(system_data.Pg0), ...
            3, length(system_data.Pg0)-3);
end

function merged = merge_structs(struct1, struct2)
    % 合并两个结构体
    merged = struct1;
    fields = fieldnames(struct2);
    for i = 1:length(fields)
        merged.(fields{i}) = struct2.(fields{i});
    end
end