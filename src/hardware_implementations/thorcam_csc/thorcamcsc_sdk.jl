#Contains functions for opening and closing SDK

function thorcamsdkinit()
    err = @ccall "thorlabs_tsi_camera_sdk.dll".tl_camera_open_sdk()::Cint #Returns zero if successful
    if err != 0
        @error "ThorCamCSC SDK Failed to Open"
    end
    return err
end


function thorcamsdkuninit()
    err = @ccall "thorlabs_tsi_camera_sdk.dll".tl_camera_close_sdk()::Cint #Returns zero if successful
    if err != 0
        @error "ThorCamCSC SDK Failed to Close"
    end
    return err
end

function shutdown(cam::ThorCamCSCCamera)
    cam.is_running = 0   # first, so a live window's reader asks the closed camera for no more frames
    is_closed = closecamera(cam)
    is_sdk_uninit = thorcamsdkuninit()

    return is_closed, is_sdk_uninit
end