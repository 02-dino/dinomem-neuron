"""Example: an OpenAI Agents SDK agent with dinomem-neuron memory tools.

    pip install openai-agents
    DINOMEM_NEURON_OWNER_LANE=1 OPENAI_API_KEY=... \
        python3 example_agent.py "what did we conclude about pricing?"

The workspace comes from the adapter config.json the installer wrote next
to this file (or DINOMEM_NEURON_WORKSPACE / DINOMEM_NEURON_REMOTE).
DINOMEM_NEURON_OWNER_LANE=1 is set by you, the application — never by the
model — and unlocks the owner-only corpus/session tools.
"""
import sys

from agents import Agent, Runner

from dinomem_neuron_tools import NEURON_TOOLS, DinomemMemoryHooks, memory_instructions

agent = Agent(
    name="dinomem-neuron assistant",
    instructions=(
        "You are a helpful assistant with long-term memory.\n\n"
        + memory_instructions()
    ),
    tools=NEURON_TOOLS,
)

if __name__ == "__main__":
    prompt = " ".join(sys.argv[1:]) or "What do you remember about my preferences?"
    result = Runner.run_sync(agent, prompt, hooks=DinomemMemoryHooks())
    print(result.final_output)
