declare module 'claude-code' {
  interface PluginState {
    'daily-pace': { limits: { kind: string; percentUsed: number; resetsAt?: string }[] }
  }
}
