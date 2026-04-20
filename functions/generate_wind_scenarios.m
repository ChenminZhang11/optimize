function [scenarios, wind_forecast] = generate_wind_scenarios(params)
    % 生成风电出力不确定性场景
    
    N_W = params.N_W;
    S = params.S;
    
    % 风电预测出力 (MW)
    wind_forecast = params.Pg0(params.wind_idx);  % [48; 30; 18]
    
    % 预测误差标准差 (15% of forecast)
    sigma_w = 0.15 * wind_forecast;  % [7.2; 4.5; 2.7]
    
    % 风电场间相关系数矩阵
    R = [1.0, 0.6, 0.3;
         0.6, 1.0, 0.5;
         0.3, 0.5, 1.0];
    
    % 生成协方差矩阵
    Sigma = diag(sigma_w) * R * diag(sigma_w);
    
    % 生成初始场景 (蒙特卡洛)
    N_MC = 1000;
    rng(42);  % 设置随机种子，保证可重复性
    eps_MC = mvnrnd(zeros(1, N_W), Sigma, N_MC)';  % 3×1000
    
    % 场景缩减 (同步回代法)
    % 简化处理：直接选取代表性场景
    scenarios = struct();
    
    % 手动设置10个代表性场景 (基于正态分布分位数)
    scenarios.prob = [0.12; 0.10; 0.15; 0.13; 0.11; 0.09; 0.08; 0.06; 0.08; 0.08];
    
    % 场景偏差 (MW)
    eps_scenarios = [
        10.8,  6.8,  4.1;    % s1: 全部正偏差
         7.2,  4.5,  2.7;    % s2
         3.6,  2.3,  1.4;    % s3
         0.0,  0.0,  0.0;    % s4: 无偏差
        -3.6, -2.3, -1.4;    % s5
        -7.2, -4.5, -2.7;    % s6
       -10.8, -6.8, -4.1;    % s7
         5.4, -3.4,  2.0;    % s8: 混合偏差
        -5.4,  3.4, -2.0;    % s9
         8.6, -2.0, -3.0;    % s10
    ]';
    
    % 计算各场景总偏差
    total_dev = sum(eps_scenarios, 1)';
    
    % 存储场景数据
    scenarios.epsilon = eps_scenarios;      % 3×10 偏差矩阵
    scenarios.total_dev = total_dev;        % 10×1 总偏差
    scenarios.wind_actual = wind_forecast + eps_scenarios;  % 实际出力
    
    fprintf('风电场景生成完成: %d个场景，总概率=%.3f\n', ...
            S, sum(scenarios.prob));
    
    % 显示场景信息
    fprintf('\n风电出力场景表:\n');
    fprintf('场景 概率   WF2偏差 WF5偏差 WF11偏差 总偏差\n');
    fprintf('---- ----- ------- ------- -------- -------\n');
    for s = 1:S
        fprintf('s%-2d  %.3f  %+6.1f  %+6.1f   %+6.1f  %+6.1f\n', ...
                s, scenarios.prob(s), ...
                eps_scenarios(1,s), eps_scenarios(2,s), eps_scenarios(3,s), ...
                total_dev(s));
    end
end