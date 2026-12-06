//+------------------------------------------------------------------+
//| ApplyPanelTemplateToAllCharts.mq5                               |
//| Applies one saved MT5 template to every currently open chart.  |
//+------------------------------------------------------------------+
#property script_show_inputs
#property strict

input string InpTemplateName     = "BattlestationRiskPanel.tpl";
input bool   InpApplyCurrentChart = true;

string TemplateName()
  {
   string name=InpTemplateName;
   if(StringLen(name)<4 || StringSubstr(name,StringLen(name)-4)!=".tpl")
      name+=".tpl";
   return name;
  }

void OnStart()
  {
   string template_name=TemplateName();
   string warning=StringFormat(
      "Apply '%s' to every open chart?\n\n"
      "This replaces each chart's current template, indicators, and EA settings.",
      template_name);
   if(MessageBox(warning,"APPLY TEMPLATE TO ALL CHARTS",
                 MB_YESNO|MB_ICONWARNING)!=IDYES)
     {
      Print("ApplyPanelTemplateToAllCharts: cancelled");
      return;
     }

   long current_id=ChartID();
   int applied=0;
   int failed=0;

   // Applying a template can unload programs on that chart. Process this
   // script's own chart last so it can finish all other charts first.
   long chart_id=ChartFirst();
   while(chart_id>=0)
     {
      long next_id=ChartNext(chart_id);
      if(chart_id!=current_id)
        {
         if(ChartApplyTemplate(chart_id,template_name)) applied++;
         else
           {
            failed++;
            PrintFormat("Template failed: chart=%I64d symbol=%s error=%d",
                        chart_id,ChartSymbol(chart_id),GetLastError());
            ResetLastError();
           }
        }
      chart_id=next_id;
     }

   PrintFormat("Template '%s': queued on %d chart(s), failed on %d chart(s)",
               template_name,applied,failed);

   if(InpApplyCurrentChart)
     {
      // Do not add code after this call: a successful apply unloads this script.
      if(!ChartApplyTemplate(current_id,template_name))
         PrintFormat("Template failed on current chart: error=%d",GetLastError());
     }
   else
      MessageBox(StringFormat("Queued on %d chart(s). Failed: %d.\nSee Experts log for details.",
                              applied,failed),
                 "TEMPLATE APPLIED",MB_OK|MB_ICONINFORMATION);
  }
