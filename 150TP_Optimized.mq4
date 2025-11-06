//+------------------------------------------------------------------+
//|                                             150TP_Optimized.mq4 |
//|                                         Copyright 2024, Optimized |
//|                                   https://www.yourwebsite.com    |
//+------------------------------------------------------------------+
#property copyright "Copyright 2024"
#property link      "https://www.yourwebsite.com"
#property version   "2.00"
#property strict
#property description "优化版快速交易脚本 - 支持自定义止盈止损"

//--- 输入参数
input int    StopLossPoints   = 0;           // 止损点数（0=不设置止损）
input int    TakeProfitPoints = 150;         // 止盈点数（0=不设置止盈）
input double LotSize          = 0.1;         // 手数
input int    Slippage         = 3;           // 滑点
input string OrderComment     = "150TP";     // 订单备注
input bool   ShowConfirmation = true;        // 是否显示确认对话框
input int    MagicNumber      = 150150;      // 魔术编号

//+------------------------------------------------------------------+
//| 自定义消息框函数 - 涨/跌选择                                        |
//+------------------------------------------------------------------+
int CustomMessageBox(string text, string caption = "")
{
   string message = text + "\n\n请选择交易方向:\n";
   message += "━━━━━━━━━━━━━━━━━━━━\n";
   message += "【确定】= 涨(做多/BUY)\n";
   message += "【取消】= 跌(做空/SELL)";
   
   return MessageBox(message, caption, MB_OKCANCEL | MB_ICONQUESTION);
}

//+------------------------------------------------------------------+
//| 获取标准化的手数                                                    |
//+------------------------------------------------------------------+
double NormalizeLotSize(double lots)
{
   double minLot = MarketInfo(Symbol(), MODE_MINLOT);
   double maxLot = MarketInfo(Symbol(), MODE_MAXLOT);
   double lotStep = MarketInfo(Symbol(), MODE_LOTSTEP);
   
   // 限制在最小和最大手数之间
   if(lots < minLot) lots = minLot;
   if(lots > maxLot) lots = maxLot;
   
   // 根据手数步长调整
   lots = MathFloor(lots / lotStep) * lotStep;
   
   // 保留小数位数
   int lotDigits = 2;
   if(lotStep < 0.01) lotDigits = 3;
   
   return NormalizeDouble(lots, lotDigits);
}

//+------------------------------------------------------------------+
//| 检查订单参数是否有效                                                |
//+------------------------------------------------------------------+
bool ValidateOrderParameters(int orderType, double lots, double price, double sl, double tp)
{
   // 检查手数
   double minLot = MarketInfo(Symbol(), MODE_MINLOT);
   double maxLot = MarketInfo(Symbol(), MODE_MAXLOT);
   
   if(lots < minLot)
   {
      Alert("错误: 手数 ", DoubleToStr(lots, 2), " 小于最小手数 ", DoubleToStr(minLot, 2));
      return false;
   }
   
   if(lots > maxLot)
   {
      Alert("错误: 手数 ", DoubleToStr(lots, 2), " 大于最大手数 ", DoubleToStr(maxLot, 2));
      return false;
   }
   
   // 检查价格
   if(price <= 0)
   {
      Alert("错误: 无效的开仓价格");
      return false;
   }
   
   // 检查止损止盈距离
   int minStops = (int)MarketInfo(Symbol(), MODE_STOPLEVEL);
   double point = MarketInfo(Symbol(), MODE_POINT);
   int digits = (int)MarketInfo(Symbol(), MODE_DIGITS);
   
   if(minStops > 0)
   {
      if(sl != 0)
      {
         double slDistance = MathAbs(price - sl) / point;
         if(slDistance < minStops && slDistance > 0)
         {
            Alert("警告: 止损距离 ", DoubleToStr(slDistance, 0), " 点小于最小要求 ", minStops, " 点");
            return false;
         }
      }
      
      if(tp != 0)
      {
         double tpDistance = MathAbs(tp - price) / point;
         if(tpDistance < minStops && tpDistance > 0)
         {
            Alert("警告: 止盈距离 ", DoubleToStr(tpDistance, 0), " 点小于最小要求 ", minStops, " 点");
            return false;
         }
      }
   }
   
   return true;
}

//+------------------------------------------------------------------+
//| 计算止盈止损价格                                                    |
//+------------------------------------------------------------------+
void CalculateSLTP(int orderType, double openPrice, int slPoints, int tpPoints, 
                   double &sl, double &tp)
{
   double point = MarketInfo(Symbol(), MODE_POINT);
   int digits = (int)MarketInfo(Symbol(), MODE_DIGITS);
   
   // 处理5位或3位报价
   double multiplier = 1.0;
   if(digits == 5 || digits == 3)
      multiplier = 10.0;
   
   sl = 0;
   tp = 0;
   
   if(orderType == OP_BUY)
   {
      if(slPoints > 0)
         sl = NormalizeDouble(openPrice - slPoints * point * multiplier, digits);
      if(tpPoints > 0)
         tp = NormalizeDouble(openPrice + tpPoints * point * multiplier, digits);
   }
   else if(orderType == OP_SELL)
   {
      if(slPoints > 0)
         sl = NormalizeDouble(openPrice + slPoints * point * multiplier, digits);
      if(tpPoints > 0)
         tp = NormalizeDouble(openPrice - tpPoints * point * multiplier, digits);
   }
}

//+------------------------------------------------------------------+
//| 执行开仓操作                                                        |
//+------------------------------------------------------------------+
int ExecuteOrder(int orderType, double lots, double price, double sl, double tp)
{
   color arrowColor = (orderType == OP_BUY) ? clrBlue : clrRed;
   
   int ticket = OrderSend(
      Symbol(),           // 交易品种
      orderType,          // 订单类型
      lots,               // 手数
      price,              // 开仓价
      Slippage,           // 滑点
      sl,                 // 止损
      tp,                 // 止盈
      OrderComment,       // 订单备注
      MagicNumber,        // 魔术编号
      0,                  // 挂单过期时间
      arrowColor          // 箭头颜色
   );
   
   return ticket;
}

//+------------------------------------------------------------------+
//| 显示订单信息                                                        |
//+------------------------------------------------------------------+
void ShowOrderInfo(int ticket, int orderType, double lots, double sl, double tp)
{
   string orderTypeText = (orderType == OP_BUY) ? "买入(做多)" : "卖出(做空)";
   
   string info = "━━━━━━━━━━━━━━━━━━━━\n";
   info += "✓ 开仓成功!\n";
   info += "━━━━━━━━━━━━━━━━━━━━\n";
   info += "订单号: " + IntegerToString(ticket) + "\n";
   info += "类型: " + orderTypeText + "\n";
   info += "品种: " + Symbol() + "\n";
   info += "手数: " + DoubleToStr(lots, 2) + "\n";
   
   if(sl > 0)
      info += "止损: " + DoubleToStr(sl, Digits) + "\n";
   else
      info += "止损: 未设置\n";
      
   if(tp > 0)
      info += "止盈: " + DoubleToStr(tp, Digits) + "\n";
   else
      info += "止盈: 未设置\n";
      
   info += "━━━━━━━━━━━━━━━━━━━━";
   
   Alert(info);
}

//+------------------------------------------------------------------+
//| 脚本主函数                                                          |
//+------------------------------------------------------------------+
void OnStart()
{
   // 检查是否允许交易
   if(!IsTradeAllowed())
   {
      Alert("━━━━━━━━━━━━━━━━━━━━\n",
            "❌ 错误: 未启用自动交易\n",
            "━━━━━━━━━━━━━━━━━━━━\n",
            "请在MT4中启用自动交易功能:\n",
            "工具 -> 选项 -> EA交易 -> 允许自动交易");
      return;
   }
   
   // 检查是否连接到服务器
   if(!IsConnected())
   {
      Alert("错误: 未连接到交易服务器!");
      return;
   }
   
   // 检查账户是否允许交易
   if(IsTradeContextBusy())
   {
      Alert("错误: 交易环境忙碌，请稍后再试");
      return;
   }
   
   // 获取市场信息
   string symbol = Symbol();
   int digits = (int)MarketInfo(symbol, MODE_DIGITS);
   
   // 刷新报价
   RefreshRates();
   
   double ask = NormalizeDouble(Ask, digits);
   double bid = NormalizeDouble(Bid, digits);
   
   // 显示方向选择对话框
   int result = CustomMessageBox("当前品种: " + symbol, "选择交易方向");
   
   int orderType;
   double openPrice;
   string orderTypeText;
   
   if(result == IDOK)  // 确定 = 做多
   {
      orderType = OP_BUY;
      openPrice = ask;
      orderTypeText = "涨(做多/BUY)";
   }
   else if(result == IDCANCEL)  // 取消 = 做空
   {
      orderType = OP_SELL;
      openPrice = bid;
      orderTypeText = "跌(做空/SELL)";
   }
   else  // 关闭窗口
   {
      return;
   }
   
   // 标准化手数
   double normalizedLots = NormalizeLotSize(LotSize);
   
   // 计算止盈止损
   double sl = 0, tp = 0;
   CalculateSLTP(orderType, openPrice, StopLossPoints, TakeProfitPoints, sl, tp);
   
   // 验证订单参数
   if(!ValidateOrderParameters(orderType, normalizedLots, openPrice, sl, tp))
   {
      return;
   }
   
   // 显示确认对话框
   if(ShowConfirmation)
   {
      string confirmMsg = "━━━━━━━━━━━━━━━━━━━━\n";
      confirmMsg += "确认开仓信息\n";
      confirmMsg += "━━━━━━━━━━━━━━━━━━━━\n";
      confirmMsg += "交易品种: " + symbol + "\n";
      confirmMsg += "交易方向: " + orderTypeText + "\n";
      confirmMsg += "手数: " + DoubleToStr(normalizedLots, 2) + "\n";
      confirmMsg += "开仓价: " + DoubleToStr(openPrice, digits) + "\n";
      
      if(TakeProfitPoints > 0)
         confirmMsg += "止盈: " + IntegerToString(TakeProfitPoints) + " 点 (" + DoubleToStr(tp, digits) + ")\n";
      else
         confirmMsg += "止盈: 未设置\n";
         
      if(StopLossPoints > 0)
         confirmMsg += "止损: " + IntegerToString(StopLossPoints) + " 点 (" + DoubleToStr(sl, digits) + ")\n";
      else
         confirmMsg += "止损: 未设置\n";
         
      confirmMsg += "━━━━━━━━━━━━━━━━━━━━\n";
      confirmMsg += "是否确认开仓?";
      
      if(MessageBox(confirmMsg, "确认开仓", MB_YESNO | MB_ICONQUESTION) == IDNO)
      {
         return;
      }
   }
   
   // 最后再刷新一次报价
   RefreshRates();
   
   if(orderType == OP_BUY)
      openPrice = NormalizeDouble(Ask, digits);
   else
      openPrice = NormalizeDouble(Bid, digits);
   
   // 重新计算止盈止损（基于最新价格）
   CalculateSLTP(orderType, openPrice, StopLossPoints, TakeProfitPoints, sl, tp);
   
   // 执行开仓
   int ticket = ExecuteOrder(orderType, normalizedLots, openPrice, sl, tp);
   
   if(ticket > 0)
   {
      ShowOrderInfo(ticket, orderType, normalizedLots, sl, tp);
      
      // 播放声音提示（可选）
      PlaySound("ok.wav");
   }
   else
   {
      int errorCode = GetLastError();
      string errorMsg = "━━━━━━━━━━━━━━━━━━━━\n";
      errorMsg += "❌ 开仓失败!\n";
      errorMsg += "━━━━━━━━━━━━━━━━━━━━\n";
      errorMsg += "错误代码: " + IntegerToString(errorCode) + "\n";
      errorMsg += "错误描述: " + ErrorDescription(errorCode) + "\n";
      errorMsg += "━━━━━━━━━━━━━━━━━━━━";
      
      Alert(errorMsg);
      PlaySound("timeout.wav");
   }
}

//+------------------------------------------------------------------+
//| 获取错误描述                                                        |
//+------------------------------------------------------------------+
string ErrorDescription(int errorCode)
{
   string errorString;
   
   switch(errorCode)
   {
      case 0:    errorString = "无错误"; break;
      case 1:    errorString = "无错误，但结果未知"; break;
      case 2:    errorString = "一般错误"; break;
      case 3:    errorString = "无效参数"; break;
      case 4:    errorString = "交易服务器忙"; break;
      case 5:    errorString = "旧版本的客户端"; break;
      case 6:    errorString = "无连接到交易服务器"; break;
      case 7:    errorString = "没有足够的权限"; break;
      case 8:    errorString = "请求太频繁"; break;
      case 9:    errorString = "不合规的操作扰乱了服务器的运行"; break;
      case 64:   errorString = "账户被禁用"; break;
      case 65:   errorString = "无效的账户"; break;
      case 128:  errorString = "交易超时"; break;
      case 129:  errorString = "无效的价格"; break;
      case 130:  errorString = "无效的止损"; break;
      case 131:  errorString = "无效的交易量"; break;
      case 132:  errorString = "市场关闭"; break;
      case 133:  errorString = "交易被禁止"; break;
      case 134:  errorString = "没有足够的资金"; break;
      case 135:  errorString = "价格改变"; break;
      case 136:  errorString = "没有报价"; break;
      case 137:  errorString = "经纪商忙"; break;
      case 138:  errorString = "重新报价"; break;
      case 139:  errorString = "订单被锁定"; break;
      case 140:  errorString = "只允许做多"; break;
      case 141:  errorString = "请求过多"; break;
      case 145:  errorString = "修改被禁止"; break;
      case 146:  errorString = "交易环境忙"; break;
      case 147:  errorString = "使用过期报价"; break;
      case 148:  errorString = "订单号无效"; break;
      case 4000: errorString = "无错误"; break;
      case 4001: errorString = "不正确的函数指针"; break;
      case 4050: errorString = "无效的函数参数"; break;
      case 4051: errorString = "无效的函数参数值"; break;
      case 4106: errorString = "未知的交易品种"; break;
      default:   errorString = "未知错误 " + IntegerToString(errorCode);
   }
   
   return errorString;
}
//+------------------------------------------------------------------+
