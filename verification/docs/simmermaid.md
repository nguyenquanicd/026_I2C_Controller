#### TOP block diagram: `m_legacy_i2c_wrap`

```mermaid
%%{init: {"theme": "base", "themeVariables": {"background": "#ffffff", "primaryColor": "#ffffff", "primaryTextColor": "#000000", "primaryBorderColor": "#000000", "lineColor": "#000000", "clusterBkg": "#ffffff", "clusterBorder": "#6a1b9a", "fontFamily": "Arial"}}}%%
flowchart LR
  subgraph TOPBOX["m_legacy_i2c_wrap (m_legacy_i2c_wrap.sv)"]
    direction LR
    u_apb_i2c["u_apb_i2c<br/>apb_i2c"]
    u_legacy_i2c_dma_cdc["u_legacy_i2c_dma_cdc<br/>m_legacy_i2c_dma_cdc"]
    u_legacy_i2c_misc["u_legacy_i2c_misc<br/>m_legacy_i2c_misc"]
  end
  PIN(["inputs of m_legacy_i2c_wrap"])
  POUT(["outputs of m_legacy_i2c_wrap"])
  u_apb_i2c -->|"w_core_dma_rx_req, w_core_dma_tx_req"| u_legacy_i2c_dma_cdc
  u_apb_i2c -->|"w_i2c_pad_scl_oen_n, w_i2c_pad_sda_oen_n"| u_legacy_i2c_misc
  u_legacy_i2c_dma_cdc -->|"w_core_dma_rx_clr, w_core_dma_tx_clr"| u_apb_i2c
  PIN -->|"i_i2c_apb_paddr, i_i2c_apb_penable, i_i2c_apb_psel +6"| u_apb_i2c
  PIN -->|"i_i2c_clk, i_i2c_dma_aclk, i_i2c_dma_areset_n +3"| u_legacy_i2c_dma_cdc
  u_apb_i2c -->|"o_i2c_apb_prdata, o_i2c_apb_pready, o_i2c_apb_pslverr +3"| POUT
  u_legacy_i2c_dma_cdc -->|"o_i2c_dma_rx_req, o_i2c_dma_tx_req"| POUT
  u_legacy_i2c_misc -->|"o_i2c_pad_scl_oe, o_i2c_pad_sda_oe"| POUT
  classDef inst fill:#ffffff,stroke:#000000,color:#000000;
  classDef pin fill:#6a1b9a,stroke:#000000,color:#ffffff;
  class u_apb_i2c,u_legacy_i2c_dma_cdc,u_legacy_i2c_misc inst;
  class PIN,POUT pin;
  style TOPBOX fill:#ffffff,stroke:#6a1b9a,stroke-width:2px
```

#### Level 1 block diagram: `apb_i2c`

```mermaid
%%{init: {"theme": "base", "themeVariables": {"background": "#ffffff", "primaryColor": "#ffffff", "primaryTextColor": "#000000", "primaryBorderColor": "#000000", "lineColor": "#000000", "clusterBkg": "#ffffff", "clusterBorder": "#6a1b9a", "fontFamily": "Arial"}}}%%
flowchart LR
  subgraph TOPBOX["apb_i2c (apb_i2c.sv)"]
    direction LR
    input_filter["input_filter<br/>i2c_input_filter"]
    byte_controller["byte_controller<br/>i2c_master_byte_ctrl"]
    ufm_controller["ufm_controller<br/>i2c_ufm_ctrl"]
    slave_controller["slave_controller<br/>i2c_slave_ctrl"]
  end
  PIN(["inputs of apb_i2c"])
  POUT(["outputs of apb_i2c"])
  input_filter -->|"scl_filtered, sda_filtered"| byte_controller
  input_filter -->|"scl_filtered, sda_filtered"| slave_controller
  PIN -->|"HCLK, HRESETn"| byte_controller
  PIN -->|"HCLK, HRESETn, scl_pad_i +1"| input_filter
  PIN -->|"HCLK, HRESETn"| slave_controller
  PIN -->|"HCLK, HRESETn"| ufm_controller
  classDef inst fill:#ffffff,stroke:#000000,color:#000000;
  classDef pin fill:#6a1b9a,stroke:#000000,color:#ffffff;
  class input_filter,byte_controller,ufm_controller,slave_controller inst;
  class PIN,POUT pin;
  style TOPBOX fill:#ffffff,stroke:#6a1b9a,stroke-width:2px
```

#### Level 1 block diagram: `m_legacy_i2c_dma_cdc`

```mermaid
%%{init: {"theme": "base", "themeVariables": {"background": "#ffffff", "primaryColor": "#ffffff", "primaryTextColor": "#000000", "primaryBorderColor": "#000000", "lineColor": "#000000", "clusterBkg": "#ffffff", "clusterBorder": "#6a1b9a", "fontFamily": "Arial"}}}%%
flowchart LR
  subgraph TOPBOX["m_legacy_i2c_dma_cdc (m_legacy_i2c_dma_cdc.sv)"]
    direction LR
    u_tx["u_tx<br/>m_legacy_i2c_dma_cdc_channel"]
    u_rx["u_rx<br/>m_legacy_i2c_dma_cdc_channel"]
  end
  PIN(["inputs of m_legacy_i2c_dma_cdc"])
  POUT(["outputs of m_legacy_i2c_dma_cdc"])
  PIN -->|"i_core_rx_req, i_dma_aclk, i_dma_areset_n +3"| u_rx
  PIN -->|"i_core_tx_req, i_dma_aclk, i_dma_areset_n +3"| u_tx
  u_rx -->|"o_core_rx_clr, o_dma_rx_req"| POUT
  u_tx -->|"o_core_tx_clr, o_dma_tx_req"| POUT
  classDef inst fill:#ffffff,stroke:#000000,color:#000000;
  classDef pin fill:#6a1b9a,stroke:#000000,color:#ffffff;
  class u_tx,u_rx inst;
  class PIN,POUT pin;
  style TOPBOX fill:#ffffff,stroke:#6a1b9a,stroke-width:2px
```

#### Level 2 block diagram: `i2c_master_byte_ctrl`

```mermaid
%%{init: {"theme": "base", "themeVariables": {"background": "#ffffff", "primaryColor": "#ffffff", "primaryTextColor": "#000000", "primaryBorderColor": "#000000", "lineColor": "#000000", "clusterBkg": "#ffffff", "clusterBorder": "#6a1b9a", "fontFamily": "Arial"}}}%%
flowchart LR
  subgraph TOPBOX["i2c_master_byte_ctrl (i2c_master_byte_ctrl.sv)"]
    direction LR
    bit_controller["bit_controller<br/>i2c_master_bit_ctrl"]
  end
  PIN(["inputs of i2c_master_byte_ctrl"])
  POUT(["outputs of i2c_master_byte_ctrl"])
  PIN -->|"clk, clk_cnt, ena +11"| bit_controller
  bit_controller -->|"i2c_al, i2c_busy, scl_o +3"| POUT
  classDef inst fill:#ffffff,stroke:#000000,color:#000000;
  classDef pin fill:#6a1b9a,stroke:#000000,color:#ffffff;
  class bit_controller inst;
  class PIN,POUT pin;
  style TOPBOX fill:#ffffff,stroke:#6a1b9a,stroke-width:2px
```

Leaf modules (no child instance, no block diagram): m_legacy_i2c_misc, i2c_input_filter, i2c_slave_ctrl, i2c_ufm_ctrl, m_legacy_i2c_dma_cdc_channel
