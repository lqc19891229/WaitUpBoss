# 大王，等我！开发与测试

[返回首页](../README.md) · [玩法手册](guide.md)

## 代码入口

[project.godot](../project.godot) 将 [village.tscn](../village.tscn) 设为主场景。[ui/main.gd](../ui/main.gd) 用 `Village.new(null, true, profile)` 创建随机卡牌棋盘，负责棋盘交互和重新开局。

复现地图时，可在测试脚本里用 `Village.new(42, true)` 固定种子。省略第二个参数的 `Village.new(42)` 会生成预建村庄，便于单独测试经济和生产规则。验证玩家实际开局时请传入 `true`。

| 想修改的内容 | 数据与规则 | 界面 |
|---|---|---|
| 地图资源池、储量、储备牌堆、可建类型、地形加成 | [terrain.gd](../data/terrain.gd) | [统一手牌与落点提示](../ui/monthly_hand.gd) |
| 资源格配对、储量扣减、废卡堆、补抽、合成扣料 | [monthly_cards.gd](../game/monthly_cards.gd) | [棋盘交互](../ui/main.gd) |
| 小妖派遣、床位、季度发牌、月结 | [village.gd](../game/village.gd) | [棋盘与岗位](../ui/main.gd) |
| 建筑分类、造价、随机卡售价、等级效果 | [buildings.gd](../data/buildings.gd) | [建筑图鉴](../ui/catalog.gd) · [管理与拆除](../ui/management.gd) |
| 配方星级、原料分组和优先级、生产预览与结算 | [recipes.gd](../data/recipes.gd) · [production.gd](../game/production.gd) | [配方、库存与口粮](../ui/production_panel.gd) |
| 士气、民心、偏好物资与离村 | [morale.gd](../game/morale.gd) · [village.gd](../game/village.gd) | [士气面板](../ui/production_panel.gd) |
| 任务池、进度、交付与通关 | [任务配置](../data/orders.gd) · [任务结算](../game/orders.gd) | [任务弹窗](../ui/orders_panel.gd) |
| 大王能力、胜场和本机存档 | [king_profile.gd](../game/king_profile.gd) | [能力面板](../ui/orders_panel.gd) |
| 商人偏好、货单、定价、随机建筑卡轮换 | [trade.gd](../game/trade.gd) | [商路](../ui/trade_panel.gd) |
| 季节产量、篝火热力、天气概率 | [seasons.gd](../data/seasons.gd) · [weather.gd](../data/weather.gd) | [四季历](../ui/production_panel.gd) |
| 警戒计分、隐匿、天劫期限 | [alert.gd](../game/alert.gd) | [警戒条与详情](../ui/alert_panel.gd) |
| 双方属性、敌阵、选敌与战斗结算 | [combat.gd](../data/combat.gd) · [battle.gd](../game/battle.gd) | [演武场](../ui/battle_panel.gd) |

建筑、资源、小妖头像和锁妖塔的绘制逻辑集中在 [ui/art.gd](../ui/art.gd)。

## 棋盘与结算

卡牌模式下，内部索引 0～7 对应资源区，8～23 对应建筑区。界面为两个区域分别从 1 开始编号。资源牌编号保存在 `cards.sources`，对应的建筑位置保存在 `cards.links`，空位用 `-1` 表示。每次移动、交换、改建或拆除建筑时同步更新关联。公开牌位的实例保存在 `cards.resource_cards`，独立的 `id`、`capacity`、`remaining` 标识每张牌；`resource_deck` 与 `discard_pile` 保存剩余储备牌和耗尽牌。图鉴仍按采集、民生、加工分类。基础建筑可用库存重复合成；随机建筑卡以 `cards.random_cards` 记录各类型数量，由 `orders.building_rewards` 和 `trade.buy_card()` 发放。基础建筑的「建造」按钮预扣建材形成待建牌，取消全退，成功放置不再扣费；持有的随机建筑牌可以从手牌直接打出，由 Village.place_random() 验证位置、库存及持有量，成功后扣除一张卡和建材。原有预付待建及改建流程也支持随机卡。

用 `game.category(i)` 获取格中建筑的生产类别。采集与加工分两阶段，阶段内按格号排序。食堂、医馆、住房和任务计数扫描全部建筑。固定地形和旧分区只用于预建村庄的回归测试。卡牌模式中的 `production.simulate()` 返回 `resource_usage`，试算不改储量，`Village.end_turn()` 在提交当月实际产量后调用 `cards.consume()` 扣量、移入废卡堆并补抽。

统一手牌由 `ui/monthly_hand.gd` 将未放置资源、预付建筑、持有随机建筑、闲置居民及待入村小妖映射为可筛选分页的卡牌视图，原始模型仍保留各类牌的独立身份。正式卡牌局每三次成功月结通过 `Village.quarterly_arrivals()` 抽四张小妖牌；超容量的牌保留在 `waiting`，`settle_waiting()` 在获床位后自动入村。旧预建村庄仅隔离季度自动发牌以便回归固定人口的经济数值。

## 局外成长存档

正式游戏使用 `user://king_growth.cfg` 记录累计通关次数，开局按胜场应用能力。单独创建 Village 且不传入第三个参数时仅使用内存记录。测试存档使用独立文件，验证完成后删除。现有村庄、任务进度和持有随机建筑卡不跨局。

## 自动化测试

在仓库根目录执行以下命令。示例使用 `godot`，如果本机命令名不同，请替换为 Godot 可执行文件的路径。

先检查主场景能否启动，再从空棋盘跑一遍卡牌和任务专项测试。

```sh
godot --headless --quit-after 6
godot --headless --script tests/food.gd
godot --headless --script tests/morale.gd
godot --headless --script tests/cards.gd
godot --headless --script tests/recruitment.gd
godot --headless --script tests/orders.gd
```

[卡牌专项测试](../tests/cards.gd) 覆盖开局发牌、两区放牌、资源关联、跨类型换位、民生建筑效果与结算顺序、错误落点、库存扣费和退料、岗位指派、特殊产出、跨月保留、末批截断、停工恢复、补抽保底、多点同时耗尽及牌堆抽空。通关测试使用 100 个地图种子，检查每局能否凑足五点通关进度。卡牌局启用士气，旧预建村庄模式保留原始地图、任务与商人牌池，便于基线回归；新配方仍可用单元测试验证。

### 按模块验证

| 测试脚本 | 验证内容 |
|---|---|
| [food.gd](../tests/food.gd) | 新地图与有限储量、原料组合及优先级、保留量、完整食品产业、士气消费、市场分页与 UI |
| [morale.gd](../tests/morale.gd) | 士气加减产、结算纯试算、偏好库存保护、离村编号清理、民心与混合通关、局外胜场及界面 |
| [orders.gd](../tests/orders.gd) | 任务抽选、改接、连续月份、交付扣费、胜场存档与跨局能力 |
| [recruitment.gd](../tests/recruitment.gd) | 每季 4 张小妖牌、免费发牌、床位限制、等待入村、统一手牌分类和建造入口 |
| [play.gd](../tests/play.gd) | 村庄基础操作、生产与任务流程 |
| [production.gd](../tests/production.gd) | 配方切换、生产目标、库存保护、口粮与短缺 |
| [buildings.gd](../tests/buildings.gd) | 建造、移动、升级、改建与拆除 |
| [catalog.gd](../tests/catalog.gd) | 建筑图鉴、随机卡持有状态和建造界面 |
| [terrain.gd](../tests/terrain.gd) | 1,000 张地图的资源分布，以及购买指定随机建筑卡的 100 局产业路线 |
| [trade.gd](../tests/trade.gd) | 商人到访、预告、交易价格、保留量、购买建筑卡与重开 |
| [basic.gd](../tests/basic.gd) | 对同一批 100 张地图分别验证不交易和只买卖物资两条路线 |
| [seasons.gd](../tests/seasons.gd) | 四季产量、冬季燃料和跨季结算 |
| [weather.gd](../tests/weather.gd) | 天气概率、灾害效果与跨年预报 |
| [alert.gd](../tests/alert.gd) | 警戒来源、隐匿、天劫期限、最后一月提交任务与失败重开 |
| [battle.gd](../tests/battle.gd) | 布阵、目标选择、行动顺序、播放与直接结算一致性、村庄状态隔离 |

### 运行全部测试

在 Bash 或 Git Bash 中执行。任一脚本返回失败时停止，方便定位问题。[fixture.gd](../tests/fixture.gd) 和 [route.gd](../tests/route.gd) 是共用的测试辅助脚本，不单独运行。

```bash
(
  for suite in food morale cards recruitment orders play production buildings catalog terrain trade basic seasons weather alert battle; do
    godot --headless --script "tests/${suite}.gd" || exit 1
  done
)
```

正式卡牌局资源表扩充为 22 种库存物资、18 种地形和 25 种建筑。新增食品物资放在库存资源表索引 15 之后，UI 使用独立食品页，商路货物和建造卡分页。`Recipes.variants()` 生成固定投入和每组可选材料的笛卡尔积；`Production.inspect_batch()` 逐组合检查并返回唯一实际扣料成本，`plan.preferred` 保留每个配方组的优先素材。原先的 `Recipes.inputs()` 返回默认首选组合供测试和基础数值查询，完整替代条件由 `Recipes.label()` 展示。
