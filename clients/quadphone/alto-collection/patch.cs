using System;
using System.Linq;
using Mono.Cecil;
using Mono.Cecil.Cil;

// Makes the Mac build's game code (Assembly-CSharp.dll) start without a Steam client or Apple's frameworks:
//   patch.exe <original> <patched>
class Patch
{
    static int Main(string[] args)
    {
        var module = ModuleDefinition.ReadModule(args[0]);
        var steam = module.Types.First(t => t.Name == "PortingManager").NestedTypes.First(t => t.Name == "SteamPlatform");

        // Not signed in, offline, no leaderboards, so the games skip their Steam features
        foreach (var name in new[] { "IsAuthenticatedUser", "IsLeaderboardEnabled", "EvaluateOnlineStatus" })
        {
            var body = steam.Methods.First(m => m.Name == name).Body;
            body.Instructions.Clear();
            body.Variables.Clear();
            body.ExceptionHandlers.Clear();
            body.Instructions.Add(Instruction.Create(OpCodes.Ldc_I4_0));
            body.Instructions.Add(Instruction.Create(OpCodes.Ret));
        }
        foreach (var ins in steam.Methods.First(m => m.Name == "AuthenticateUser").Body.Instructions)
            if (ins.OpCode == OpCodes.Ldc_I4_1)
                ins.OpCode = OpCodes.Ldc_I4_0;

        // Alto's Adventure loads the local profile on startup, and the Steam avatar for it throws. Keep the profile (the
        // save is filed under its id), drop SetImage(GetAvatar(...).Result): from the dup of the new profile to the call
        var il = steam.Methods.First(m => m.Name == "GetLocalUserProfile").Body.Instructions;
        var setImage = il.First(i => i.OpCode == OpCodes.Callvirt && ((MethodReference)i.Operand).Name == "SetImage");
        int start = il.IndexOf(setImage);
        while (il[start].OpCode != OpCodes.Dup)
            start--;
        for (int i = start; i <= il.IndexOf(setImage); i++)
        {
            il[i].OpCode = OpCodes.Nop;
            il[i].Operand = null;
        }

        // The Mac build calls Apple's Game Center, which the Linux player doesn't have. Pop the arguments of its void
        // calls instead
        foreach (var type in module.GetTypes())
            foreach (var method in type.Methods.Where(m => m.HasBody))
            {
                var body = method.Body.Instructions;
                for (int i = 0; i < body.Count; i++)
                {
                    var ins = body[i];
                    if ((ins.OpCode != OpCodes.Call && ins.OpCode != OpCodes.Callvirt) || !(ins.Operand is MethodReference callee))
                        continue;
                    if (callee.DeclaringType.Namespace != "UnityEngine.SocialPlatforms.GameCenter")
                        continue;
                    int arguments = callee.Parameters.Count + (callee.HasThis ? 1 : 0);
                    if (callee.ReturnType.FullName != "System.Void" || arguments == 0)
                    {
                        Console.Error.WriteLine("Can't remove " + callee.FullName + " from " + type.FullName + "." + method.Name);
                        return 1;
                    }
                    ins.OpCode = OpCodes.Pop;
                    ins.Operand = null;
                    for (int p = 1; p < arguments; p++)
                        method.Body.GetILProcessor().InsertAfter(ins, Instruction.Create(OpCodes.Pop));
                }
            }

        module.Write(args[1]);
        return 0;
    }
}
