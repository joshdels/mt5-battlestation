//+------------------------------------------------------------------+
//| AgentHost.mqh  -  the baseplate you click bricks onto            |
//|                                                                  |
//| Holds an array of IAgent*, and fans MT5's lifecycle callbacks    |
//| out to every one of them. Adding a feature = Register() one      |
//| more agent. Removing one = delete one line. That is the Lego.    |
//+------------------------------------------------------------------+
#ifndef BS_AGENTHOST_MQH
#define BS_AGENTHOST_MQH

#include "IAgent.mqh"
#include "Context.mqh"

class AgentHost
  {
private:
   IAgent           *m_agents[];
   Context           m_ctx;

public:
   Context *Ctx() { return &m_ctx; }

   // Snap a brick onto the baseplate. Takes ownership (frees on deinit).
   void Register(IAgent *a)
     {
      int n = ArraySize(m_agents);
      ArrayResize(m_agents, n + 1);
      m_agents[n] = a;
     }

   bool Init(const string symbol)
     {
      m_ctx.Refresh(symbol);
      for(int i = 0; i < ArraySize(m_agents); i++)
         if(!m_agents[i].OnInit(&m_ctx))
           {
            PrintFormat("[AgentHost] %s failed to init", m_agents[i].Name());
            return false;
           }
      return true;
     }

   void Tick()
     {
      for(int i = 0; i < ArraySize(m_agents); i++)
         m_agents[i].OnTick(&m_ctx);
     }

   void ChartEvt(const int id, const long &lp, const double &dp, const string &sp)
     {
      for(int i = 0; i < ArraySize(m_agents); i++)
         m_agents[i].OnChartEvt(&m_ctx, id, lp, dp, sp);
     }

   void Deinit()
     {
      for(int i = 0; i < ArraySize(m_agents); i++)
        {
         m_agents[i].OnDeinit(&m_ctx);
         delete m_agents[i];
        }
      ArrayFree(m_agents);
     }
  };

#endif
