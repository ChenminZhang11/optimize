function plot_convergence(convergence, params)
    % 绘制收敛曲线（改为4个独立图形，不再使用subplot）

    iterations = 1:length(convergence);
    [min_cost, min_idx] = min(convergence);

    %% 图1：主收敛曲线
    figure('Position', [100, 100, 800, 600]);
    semilogy(iterations, convergence, 'b-', 'LineWidth', 2);
    xlabel('迭代次数', 'FontSize', 11);
    ylabel('最优适应度 (总期望成本)', 'FontSize', 11);
    title('IHPSO算法收敛曲线', 'FontSize', 12, 'FontWeight', 'bold');
    grid on;
    hold on;
    plot(min_idx, min_cost, 'ro', 'MarkerSize', 8, 'LineWidth', 2);
    text(min_idx, min_cost*1.05, sprintf('最优值: %.0f', min_cost), ...
         'HorizontalAlignment', 'center', 'FontSize', 10, 'FontWeight', 'bold');
    hold off;
    saveas(gcf, 'convergence_main.png');
    fprintf('主收敛曲线已保存为 convergence_main.png\n');

    %% 图2：每代改进幅度
    if length(convergence) > 1
        improvements = convergence(1:end-1) - convergence(2:end);
        improvements(improvements < 0) = 0;  % 只显示改进
        figure('Position', [150, 150, 800, 600]);
        bar(improvements, 'FaceColor', [0.2, 0.6, 0.8], 'EdgeColor', 'none');
        xlabel('迭代次数', 'FontSize', 11);
        ylabel('改进幅度', 'FontSize', 11);
        title('每代改进幅度', 'FontSize', 12, 'FontWeight', 'bold');
        grid on;
        saveas(gcf, 'convergence_improvement.png');
        fprintf('改进幅度图已保存为 convergence_improvement.png\n');
    else
        fprintf('迭代次数不足，跳过改进幅度图。\n');
    end

    %% 图3：相对成本收敛曲线
    relative_cost = convergence / convergence(1);
    figure('Position', [200, 200, 800, 600]);
    plot(iterations, relative_cost, 'r-', 'LineWidth', 2);
    xlabel('迭代次数', 'FontSize', 11);
    ylabel('相对成本 (初始成本=1)', 'FontSize', 11);
    title('相对成本收敛曲线', 'FontSize', 12, 'FontWeight', 'bold');
    grid on;
    
    % 添加收敛速度标记
    conv_90 = find(relative_cost <= 0.9, 1);
    conv_95 = find(relative_cost <= 0.95, 1);
    conv_99 = find(relative_cost <= 0.99, 1);
    
    hold on;
    if ~isempty(conv_90)
        plot(conv_90, relative_cost(conv_90), 'go', 'MarkerSize', 8, 'LineWidth', 2);
        text(conv_90, relative_cost(conv_90)*0.95, sprintf('90%%@%d', conv_90), ...
             'HorizontalAlignment', 'center', 'FontSize', 9);
    end
    if ~isempty(conv_95)
        plot(conv_95, relative_cost(conv_95), 'mo', 'MarkerSize', 8, 'LineWidth', 2);
        text(conv_95, relative_cost(conv_95)*1.05, sprintf('95%%@%d', conv_95), ...
             'HorizontalAlignment', 'center', 'FontSize', 9);
    end
    hold off;
    saveas(gcf, 'convergence_relative.png');
    fprintf('相对成本曲线已保存为 convergence_relative.png\n');

    %% 图4：收敛性能统计（文本图）
    figure('Position', [250, 250, 600, 500]);
    axis off;
    
    stats_text = sprintf('收敛统计:\n');
    stats_text = sprintf('%s最优成本: %.0f 元\n', stats_text, min_cost);
    stats_text = sprintf('%s收敛迭代: %d 代\n', stats_text, min_idx);
    stats_text = sprintf('%s总迭代数: %d 代\n', stats_text, length(convergence));
    stats_text = sprintf('%s最终改进: %.1f%%\n', stats_text, ...
                        (convergence(1) - min_cost) / convergence(1) * 100);
    
    if ~isempty(conv_90)
        stats_text = sprintf('%s90%%收敛: %d 代\n', stats_text, conv_90);
    end
    if ~isempty(conv_95)
        stats_text = sprintf('%s95%%收敛: %d 代\n', stats_text, conv_95);
    end
    if ~isempty(conv_99)
        stats_text = sprintf('%s99%%收敛: %d 代\n', stats_text, conv_99);
    end
    
    text(0.1, 0.5, stats_text, 'FontSize', 11, 'FontName', 'Consolas', ...
         'VerticalAlignment', 'middle');
    title('收敛性能统计', 'FontSize', 12, 'FontWeight', 'bold');
    saveas(gcf, 'convergence_stats.png');
    fprintf('收敛统计图已保存为 convergence_stats.png\n');

   
end