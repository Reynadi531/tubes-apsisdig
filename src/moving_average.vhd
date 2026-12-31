-- Synthesizable RTL for 4-sample moving average filter.
-- Synthesis top: moving_average_core
-- Simulation testbench moved to: tb/tb_moving_average.vhd

library ieee;
use ieee.std_logic_1164.all;
use ieee.numeric_std.all;

entity moving_average_core is
    port (
        clk        : in  std_logic;
        rst_n      : in  std_logic;
        in_valid   : in  std_logic;
        in_ready   : out std_logic;
        sample_in  : in  std_logic_vector(7 downto 0);
        out_valid  : out std_logic;
        sample_out : out std_logic_vector(7 downto 0)
    );
end entity moving_average_core;

architecture rtl of moving_average_core is
    type state_type is (idle, sub_old, add_new, output_result);
    signal state          : state_type;
    signal history        : unsigned(31 downto 0);
    signal sum            : unsigned(9 downto 0);
    signal pending_sample : unsigned(7 downto 0);
begin
    in_ready <= '1' when state = idle else '0';

    process (clk)
    begin
        if rising_edge(clk) then
            if rst_n = '0' then
                state          <= idle;
                history        <= (others => '0');
                sum            <= (others => '0');
                pending_sample <= (others => '0');
                out_valid      <= '0';
                sample_out     <= (others => '0');
            else
                out_valid <= '0';
                case state is
                    when idle =>
                        if in_valid = '1' then
                            pending_sample <= unsigned(sample_in);
                            state <= sub_old;
                        end if;
                    when sub_old =>
                        -- The oldest sample is already included in the running sum.
                        sum <= sum - resize(history(31 downto 24), sum'length);
                        state <= add_new;
                    when add_new =>
                        sum <= sum + resize(pending_sample, sum'length);
                        history <= history(23 downto 0) & pending_sample;
                        state <= output_result;
                    when output_result =>
                        -- At most 4 * 255 fits in 10 bits. Discarding two bits divides by four.
                        sample_out <= std_logic_vector(sum(9 downto 2));
                        out_valid <= '1';
                        state <= idle;
                end case;
            end if;
        end if;
    end process;
end architecture rtl;
