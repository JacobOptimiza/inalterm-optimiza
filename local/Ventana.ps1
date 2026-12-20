Add-Type -Namespace Compact -Name Window -MemberDefinition @"
    private delegate bool EnumCallback(IntPtr hwnd,IntPtr lparam);
    [System.Runtime.InteropServices.DllImport("user32.dll")]private static extern bool EnumWindows(EnumCallback f,IntPtr p);
    [System.Runtime.InteropServices.DllImport("user32.dll")]private static extern uint GetWindowThreadProcessId(IntPtr h,out uint id);
    [System.Runtime.InteropServices.DllImport("user32.dll")]private static extern int GetWindowTextLengthW(IntPtr h);
    [System.Runtime.InteropServices.DllImport("user32.dll")]public static extern bool PostMessageW(IntPtr h,uint msg,IntPtr w,IntPtr l);
    public static IntPtr Find(int pid) {
        IntPtr found=IntPtr.Zero;
        EnumWindows((h,p)=>{uint id; GetWindowThreadProcessId(h,out id);
            if(id==pid && GetWindowTextLengthW(h)>0){found=h;return false;}
            return true;
        },IntPtr.Zero);
        return found;
    }
"@
