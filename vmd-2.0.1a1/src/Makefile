
# Makefile for vmd
# VMD for LINUXAMD64, version 2.0.1a1 (July 18, 2026)

.SILENT:

CD          = cd
COPY        = cp
COPYDIR     = cp -r
MAKEDIR     = mkdir -p
MOVE        = mv -f
DELETE      = rm -f
DELETEDIR   = rm -rf
ECHO        = echo
TAR         = tar
COMPRESS    = compress
GNUCOMPRESS = /usr/local/bin/gzip
LATEX       = latex

# makefile configuration, suffixes
VPATH                   = .:../LINUXAMD64
SHELL                   = /bin/sh
.SUFFIXES: .C .c .cu ..c .i .o .avxo .avx2o .avx512o .avx512ero .neono .sveo .ptx


# C++ source files
VMD_CCPP      =	OpenGLDisplayDevice.C \
		OpenGLPbufferDisplayDevice.C \
		OpenGLExtensions.C \
		OpenGLRenderer.C \
		OpenGLShader.C \
		OpenGLCache.C \
		colvar.C \
		colvar_gpu_calc.C \
		colvar_gpu_support.C \
		colvar_neuralnetworkcompute.C \
		colvar_rotation_derivative.C \
		colvaratoms.C \
		colvaratoms_gpu.C \
		colvarbias.C \
		colvarbias_abf.C \
		colvarbias_abmd.C \
		colvarbias_alb.C \
		colvarbias_histogram.C \
		colvarbias_histogram_reweight_amd.C \
		colvarbias_meta.C \
		colvarbias_opes.C \
		colvarbias_restraint.C \
		colvarcomp.C \
		colvarcomp_alchlambda.C \
		colvarcomp_angles.C \
		colvarcomp_apath.C \
		colvarcomp_combination.C \
		colvarcomp_coordnums.C \
		colvarcomp_distances.C \
		colvarcomp_gpath.C \
		colvarcomp_neuralnetwork.C \
		colvarcomp_protein.C \
		colvarcomp_rotations.C \
		colvarcomp_torchann.C \
		colvarcomp_volmaps.C \
		colvardeps.C \
		colvargrid.C \
		colvargrid_integrate.C \
		colvarmodule.C \
		colvarparams.C \
		colvarparse.C \
		colvarproxy.C \
		colvarproxy_gpu.C \
		colvarproxy_io.C \
		colvarproxy_replicas.C \
		colvarproxy_system.C \
		colvarproxy_tcl.C \
		colvarproxy_vmd.C \
		colvarproxy_volmaps.C \
		colvars_memstream.C \
		colvarscript.C \
		colvarscript_commands.C \
		colvarscript_commands_bias.C \
		colvarscript_commands_colvar.C \
		colvartypes.C \
		colvarvalue.C \
		nr_jacobi.C \
		IMDMgr.C \
		IMDSim.C \
		IMDSimThread.C \
		CmdIMD.C \
		imd.C \
		OptiXDisplayDevice.C \
		OptiXRenderer.C \
		LibTachyonDisplayDevice.C \
		P_VRPNTracker.C \
		P_VRPNButtons.C \
		P_VRPNFeedback.C \
		P_RotateTool.C \
		androidvmdstart.C \
		Animation.C \
		ArtDisplayDevice.C \
		AtomColor.C \
		AtomParser.C \
		AtomLexer.C \
		AtomRep.C \
		AtomSel.C \
		Axes.C \
		BaseMolecule.C \
		Benchmark.C \
		BondSearch.C \
		CmdAnimate.C \
		CmdColor.C \
		CmdDisplay.C \
		CmdLabel.C \
		CmdMaterial.C \
		CmdMenu.C \
		CmdMol.C \
		CmdRender.C \
		CmdTrans.C \
		CommandQueue.C \
		CoorPluginData.C \
		CUDAAccel.C \
		DisplayDevice.C \
		Displayable.C \
		DisplayRocker.C \
		DispCmds.C \
		DrawMolecule.C \
		DrawMolItem.C \
		DrawMolItem2.C \
		DrawMolItemRibbons.C \
		DrawMolItemMSMS.C \
		DrawMolItemNanoShaper.C \
		DrawMolItemRings.C \
		DrawMolItemOrbital.C \
		DrawMolItemQuickSurf.C \
		DrawMolItemSurface.C \
		DrawMolItemVolume.C \
		DrawMolItemGlycan.C \
		DrawForce.C \
		DrawRingsUtils.C \
		FastPBC.C \
		FileRenderList.C \
		FileRenderer.C \
		FPS.C \
		GaussianBlur.C \
		GelatoDisplayDevice.C \
		GeometryAngle.C \
		GeometryAtom.C \
		GeometryBond.C \
		GeometryDihedral.C \
		GeometryList.C \
		GeometryMol.C \
		GeometrySpring.C \
		GraphLayout.C \
		Hershey.C \
		HMDMgr.C \
		Inform.C \
		ImageIO.C \
		Isosurface.C \
		JRegex.C \
		JString.C \
		macosxvmdstart.C \
		MaterialList.C \
		Matrix4.C \
		MayaDisplayDevice.C \
		MDFF.C \
		Measure.C \
		MeasureCluster.C \
		MeasurePBC.C \
		MeasureRDF.C \
		MeasureQCP.C \
		MeasureSurface.C \
		MeasureSymmetry.C \
		MeasureVolInterior.C \
		MobileInterface.C \
		MobileButtons.C \
		MobileTracker.C \
		Molecule.C \
		MoleculeList.C \
		MoleculeGraphics.C \
		MolFilePlugin.C \
		Mouse.C \
		MSMSInterface.C \
		NanoShaperInterface.C \
		Orbital.C \
		OrbitalJIT.C \
		PeriodicTable.C \
		P_JoystickTool.C \
		P_TugTool.C \
		P_GrabTool.C \
		P_PrintTool.C \
		P_PinchTool.C \
		P_UIVR.C \
		P_Buttons.C \
		P_Tracker.C \
		P_Tool.C \
		P_CmdTool.C \
		P_SensorConfig.C \
		ParseTree.C \
		PickList.C \
		PickModeAddBond.C \
		PickModeCenter.C \
		PickModeForce.C \
		PickModeList.C \
		PickModeMolLabel.C \
		PickModeMove.C \
		PickModeUser.C \
		PlainTextInterp.C \
		PluginMgr.C \
		POV3DisplayDevice.C \
		PSDisplayDevice.C \
		QMData.C \
		QMTimestep.C \
		QuickSurf.C \
		RadianceDisplayDevice.C \
		RayShadeDisplayDevice.C \
		R3dDisplayDevice.C \
		RenderManDisplayDevice.C \
		Scene.C \
		ScaleSpaceFilter.C \
		SecondaryStructure.C \
		Segmentation.C \
		SnapshotDisplayDevice.C \
		Spaceball.C \
		SpaceballButtons.C \
		SpaceballTracker.C \
		SpatialSearch.C \
		SpringTool.C \
		Stage.C \
		STLDisplayDevice.C \
		Surf.C \
		SymbolTable.C \
		TachyonDisplayDevice.C \
		Timestep.C \
		UIObject.C \
		UIText.C \
		VideoStream.C \
		VMDApp.C \
		VMDCollab.C \
		VMDDir.C \
		VMDDisplayList.C \
		VMDMenu.C \
		VMDQuat.C \
		VMDTitle.C \
		VolCPotential.C \
		VolMapCreate.C \
		VolMapCreateILS.C \
		VolumetricData.C \
		VolumeTexture.C \
		Voltool.C \
		VrmlDisplayDevice.C \
		Vrml2DisplayDevice.C \
		Watershed.C \
		WavefrontDisplayDevice.C \
		WKFThreads.C \
		WKFUtils.C \
		utilities.C \
		util_simd.C \
		vmd.C \
		vmdmain.C \
		X3DDisplayDevice.C \
		GlycanReader.C \
		ColorInfo.C \
		TclCommands.C \
		TclFastPBC.C \
		TclMDFF.C \
		TclMeasure.C \
		TclMolInfo.C \
		TclTextInterp.C \
		TclVec.C \
		TclGraphics.C \
		TclGraphLayout.C \
		TclSegmentation.C \
		TclVolMap.C \
		TclVoltool.C \
		cmd_animate.C \
		cmd_collab.C \
		cmd_color.C \
		cmd_display.C \
		cmd_imd.C \
		cmd_label.C \
		cmd_material.C \
		cmd_menu.C \
		cmd_mobile.C \
		cmd_mol.C \
		cmd_mouse.C \
		cmd_parallel.C \
		cmd_plugin.C \
		cmd_profile.C \
		cmd_render.C \
		cmd_spaceball.C \
		cmd_tool.C \
		cmd_trans.C \
		cmd_user.C \
		cmd_util.C \
		cmd_videostream.C \
		cmd_vmdbench.C \
		tcl_commands.C \
		VMDTkMenu.C \
		ColorFltkMenu.C \
		DisplayFltkMenu.C \
		FileChooserFltkMenu.C \
		GraphicsFltkBuilder.C \
		SelectionFltkMenu.C \
		GeometryFltkMenu.C \
		MaterialFltkMenu.C \
		MolBrowser.C \
		RenderFltkMenu.C \
		SaveTrajectoryFltkMenu.C \
		VMDFltkMenu.C \
		MainFltkMenu.C \
		ToolFltkMenu.C \
		frame_selector.C

# CPU-specific SIMD C++ source files for runtime dispatch
VMD_CCPP_AVX      = 
VMD_CCPP_AVX2     = 
VMD_CCPP_AVX512   = 
VMD_CCPP_AVX512ER = 
VMD_CCPP_NEON     = 
VMD_CCPP_SVE      = 

# C source files
VMD_CC      = 	glwin.c \
		c_compiler.c \
		hash.c \
		inthash.c \
		intstack.c \
		ptrstack.c \
		msmpot.c \
		msmpot_compute.c \
		msmpot_cubic.c \
		msmpot_setup.c \
		vmdsock.c \
		vmddlopen.c \
		vmdfsinfo.c \
		pcre.c \
		fitrms.c

# CUDA source files
VMD_CU      = 	msmpot_cuda.cu \
		msmpot_cuda_latcut.cu \
		msmpot_cuda_shortrng.cu \
		CUDABench.cu \
		CUDAClearDevice.cu \
		CUDADispCmds.cu \
		CUDAFastPBC.cu \
		CUDAGaussianBlur.cu \
		CUDAMarchingCubes.cu \
		CUDAMDFF.cu \
		CUDAMeasureRDF.cu \
		CUDAMeasureQCP.cu \
		CUDAWrapNVML.cu \
		CUDAOrbital.cu \
		CUDAParPrefixOps.cu \
		CUDAQuickSurf.cu \
		CUDASegmentation.cu \
		CUDASpatialSearch.cu \
		CUDASort.cu \
		CUDAUtil.cu \
		CUDAVolCPotential.cu \
		CUDAVolMapCreateILS.cu \
		CUDAWatershed.cu

# Header files
VMD_H       = 	OpenGLDisplayDevice.h \
		OpenGLPbufferDisplayDevice.h \
		OpenGLExtensions.h \
		OpenGLRenderer.h \
		OpenGLShader.h \
		OpenGLCache.h \
		colvar.h \
		colvar_UIestimator.h \
		colvar_arithmeticpath.h \
		colvar_geometricpath.h \
		colvar_gpu_calc.h \
		colvar_gpu_support.h \
		colvar_neuralnetworkcompute.h \
		colvar_rotation_derivative.h \
		colvaratoms.h \
		colvaratoms_gpu.h \
		colvarbias.h \
		colvarbias_abf.h \
		colvarbias_abmd.h \
		colvarbias_alb.h \
		colvarbias_histogram.h \
		colvarbias_histogram_reweight_amd.h \
		colvarbias_meta.h \
		colvarbias_opes.h \
		colvarbias_restraint.h \
		colvarcomp.h \
		colvarcomp_torchann.h \
		colvardeps.h \
		colvargrid.h \
		colvargrid_def.h \
		colvargrid_integrate.h \
		colvarmodule.h \
		colvarmodule_refs.h \
		colvarmodule_utils.h \
		colvarparams.h \
		colvarparse.h \
		colvarproxy.h \
		colvarproxy_gpu.h \
		colvarproxy_io.h \
		colvarproxy_replicas.h \
		colvarproxy_system.h \
		colvarproxy_tcl.h \
		colvarproxy_vmd.h \
		colvarproxy_vmd_version.h \
		colvarproxy_volmaps.h \
		colvars_memstream.h \
		colvars_version.h \
		colvarscript.h \
		colvarscript_commands.h \
		colvarscript_commands_bias.h \
		colvarscript_commands_colvar.h \
		colvartypes.h \
		colvarvalue.h \
		nr_jacobi.h \
		CUDAKernels.h \
		imd.h \
		IMDMgr.h \
		IMDSim.h \
		IMDSimThread.h \
		CmdIMD.h \
		OptiXDisplayDevice.h \
		OptiXRenderer.h \
		LibTachyonDisplayDevice.h \
		P_VRPNTracker.h \
		P_VRPNButtons.h \
		P_VRPNFeedback.h \
		P_RotateTool.h \
		Animation.h \
		ArtDisplayDevice.h \
		Atom.h \
		AtomColor.h \
		AtomParser.h \
		AtomRep.h \
		AtomSel.h \
		Axes.h \
		BaseMolecule.h \
		Benchmark.h \
		BondSearch.h \
		CmdAnimate.h \
		CmdColor.h \
		CmdDisplay.h \
		CmdLabel.h \
		CmdMaterial.h \
		CmdMenu.h \
		CmdMol.h \
		CmdRender.h \
		CmdTrans.h \
		Command.h \
		CommandQueue.h \
		CoorData.h \
		CUDAAccel.h \
		CoorPluginData.h \
		DepthSortObj.h \
		DispCmds.h \
		DisplayDevice.h \
		Displayable.h \
		DisplayRocker.h \
		DrawMolecule.h \
		DrawMolItem.h \
		DrawMolItemSolventPoints.data \
		DrawForce.h \
		GelatoDisplayDevice.h \
		FPS.h \
		FileRenderList.h \
		FileRenderer.h \
		Fragment.h \
		GeometryAngle.h \
		GeometryAtom.h \
		GeometryBond.h \
		GeometryDihedral.h \
		GeometryList.h \
		GeometryMol.h \
		GeometrySpring.h \
		Hershey.h \
		Inform.h \
		ImageIO.h \
		Isosurface.h \
		JRegex.h \
		JString.h \
		macosxvmdstart.h \
		MaterialList.h \
		Matrix4.h \
		MayaDisplayDevice.h \
		Measure.h \
		MeasureSymmetry.h \
		Molecule.h \
		MoleculeGraphics.h \
		MoleculeList.h \
		MolFilePlugin.h \
		Mouse.h \
		MSMSInterface.h \
		NameList.h \
		NanoShaperInterface.h \
		PeriodicTable.h \
		Orbital.h \
		P_JoystickTool.h \
		P_TugTool.h \
		P_PinchToo.h \
		P_GrabTool.h \
		P_PrintTool.h \
		P_Feedback.h \
		P_UIVR.h \
		P_Buttons.h \
		P_Tracker.h \
		P_CmdTool.h \
		P_SensorConfig.h \
		P_Tool.h \
		ParseTree.h \
		PickList.h \
		PickMode.h \
		PickModeAddBond.h \
		PickModeCenter.h \
		PickModeForce.h \
		PickModeList.h \
		PickModeMolLabel.h \
		PickModeMove.h \
		Pickable.h \
		PlainTextInterp.h \
		PluginMgr.h \
		PointerTool.h \
		POV3DisplayDevice.h \
		PSDisplayDevice.h \
		QMData.h \
		QMTimestep.h \
		RadianceDisplayDevice.h \
		RayShadeDisplayDevice.h \
		R3dDisplayDevice.h \
		ResizeArray.h \
		RenderManDisplayDevice.h \
		Residue.h \
		Scene.h \
		SecondaryStructure.h \
		SnapshotDisplayDevice.h \
		SortableArray.h \
		Spaceball.h \
		SpaceballButtons.h \
		SpaceballTracker.h \
		SpatialSearch.h \
		SpringTool.h \
		Stack.h \
		Stage.h \
		STLDisplayDevice.h \
		Surf.h \
		SymbolTable.h \
		TachyonDisplayDevice.h \
		TextEvent.h \
		TextInterp.h \
		Timestep.h \
		UIObject.h \
		UIText.h \
		VideoStream.h \
		VMDApp.h \
		VMDDir.h \
		VMDDisplayList.h \
		VMDMenu.h \
		VMDQuat.h \
		VMDTitle.h \
		VolCPotential.h \
		VolMapCreate.h \
		VolumetricData.h \
		VolumeTexture.h \
		Voltool.h \
		VrmlDisplayDevice.h \
		Vrml2DisplayDevice.h \
		Watershed.h \
		WavefrontDisplayDevice.h \
		X3DDisplayDevice.h \
		GlycanReader.h \
		utilities.h \
		pcre.h \
		pcreinternal.h \
		pcretables.h \
		vmdsock.h \
		fitrms.h \
		TclCommands.h \
		TclTextInterp.h \
		tcl_commands.h \
		VMDTkMenu.h \
		plugin.h \
		molfile_plugin.h \
		libmolfile_plugin.h \
		ColorFltkMenu.h \
		DisplayFltkMenu.h \
		FileChooserFltkMenu.h \
		GeometryFltkMenu.h \
		GraphicsFltkBuilder.h \
		GraphicsFltkReps.h \
		SelectionFltkMenu.h \
		MaterialFltkMenu.h \
		MolBrowser.h \
		RenderFltkMenu.h \
		SaveTrajectoryFltkMenu.h \
		VMDFltkMenu.h \
		MainFltkMenu.h \
		ToolFltkMenu.h \
		frame_selector.h

# Header files
VMD_PTX     = 	OptiXShaders.ptx

# yacc and lex files
VMD_YACC    = 	AtomParser.y

VMD_LEX     = 	AtomLexer.l

# Misc. data file
VMD_DATA    = 	.vmdsensors .vmdrc

VMD_EXTRA          = 	

VMD_OTHER_EXE      = 	../lib/stride/stride_LINUXAMD64 ../lib/surf/surf_LINUXAMD64 ../lib/tachyon/tachyon_LINUXAMD64

VMD_OTHER_NAMES    = 	stride_LINUXAMD64

VMD_MAIN_DIR_FILES = 	Announcement FEEDBACK LICENSE README configure

# Turn things into objects
VMD_OBJS_AVXO      = $(VMD_CCPP_AVX:.C=.avxo)
VMD_OBJS_AVX2O     = $(VMD_CCPP_AVX2:.C=.avx2o)
VMD_OBJS_AVX512O   = $(VMD_CCPP_AVX512:.C=.avx512o)
VMD_OBJS_AVX512ERO = $(VMD_CCPP_AVX512ER:.C=.avx512ero)
VMD_OBJS_NEONO     = $(VMD_CCPP_NEON:.C=.neono)
VMD_OBJS_SVEO      = $(VMD_CCPP_SVE:.C=.sveo)
VMD_OBJS_DISPATCH = $(VMD_OBJS_AVXO) $(VMD_OBJS_AVX2O) $(VMD_OBJS_AVX512O) $(VMD_OBJS_AVX512ERO) $(VMD_OBJS_NEONO) $(VMD_OBJS_SVEO)

VMD_OBJS    = $(VMD_OBJS_DISPATCH) $(VMD_CCPP:.C=.o) $(VMD_CC:.c=.o) $(VMD_CU:.cu=.o)

INCDIRS     =    -I../lib/actc/include    -I../lib/libsball/include   -I/usr/local/encap/NVIDIA-OptiX-SDK-6.5.0-linux64/include -I/usr/local/cuda-10.2/include -I/Projects/vmd/vmd/lib/libpng/include -I../lib/tachyon/include -I../lib/vrpn/vrpn -I../lib/vrpn/quat  -I/Projects/vmd/vmd/lib/zlib/include -I../lib/tcl/include -I../lib/tk/include -I../plugins/include -I../plugins/LINUXAMD64/molfile -I../lib/netcdf/include -I../lib/fltk/include -I../lib/fltk/include/images  -I.

LIBS        = -lGL  -L/usr/X11R6/lib64 -lGL -lX11 -lactc  -Wl,-rpath -Wl,$$ORIGIN/ -lcudart_static -lrt  -lsball -lXinerama -lXi -loptixu -loptix -lpng16 -ltachyon -lvrpn -lquat -lpthread -lz -ltk8.6 -lX11 -ltcl8.6  -lmolfile_plugin -lnetcdf -lfltk  -lfltk_images -lfltk_png -lfltk_z -lfltk_jpeg -lXft -lfontconfig  -lfreetype -pthread -lpthread -ldl -lm -lwayland-cursor -lwayland-client -lxkbcommon -lpangocairo-1.0 -lpango-1.0 -lgobject-2.0 -lglib-2.0 -lcairo -lX11 -ldl -ldbus-1 -lgtk-3 -lgdk-3 -lpangocairo-1.0 -lpango-1.0 -latk-1.0 -lcairo-gobject -lcairo -lgdk_pixbuf-2.0 -lgio-2.0 -lgobject-2.0 -lglib-2.0 -lpangocairo-1.0 -lpango-1.0 -lgobject-2.0 -lglib-2.0 -lcairo -lXinerama -lXcursor -lXfixes -lXrender -lX11 -lm -ldl $(VMDEXTRALIBS)

LIBDIRS     =    -L../lib/actc/lib_LINUXAMD64  -L/usr/local/cuda-10.2/lib64  -L../lib/libsball/lib_LINUXAMD64   -L/usr/local/encap/NVIDIA-OptiX-SDK-6.5.0-linux64/lib64 -L/Projects/vmd/vmd/lib/libpng/lib_LINUXAMD64 -L../lib/tachyon/lib_LINUXAMD64 -L../lib/vrpn/lib_LINUXAMD64  -L/Projects/vmd/vmd/lib/zlib/lib_LINUXAMD64 -L../lib/tcl/lib_LINUXAMD64 -L../lib/tk/lib_LINUXAMD64  -L../plugins/LINUXAMD64/molfile -L../lib/netcdf/lib_LINUXAMD64 -L../lib/fltk/LINUXAMD64 

DEFINES     = -DVMDOPENGL -DVMDOPENGLPBUFFER -DVMDGLXPBUFFER  -DVMDACTC  -DVMDCOLVARS -DVMDCUDA -DMSMPOT_CUDA -DVMDIMD -DVMDLIBSBALL -DVMDXINERAMA -DVMDXINPUT -DVMDLIBOPTIX -DVMDOPTIX_INTERACTIVE_OPENGL -DVMDOPTIXRTRT -DVMDLIBPNG -DVMDLIBTACHYON -DVMDVRPN -DVMDTHREADS -DWKFTHREADS -DUSEPOSIXTHREADS -D_REENTRANT -DVMDZLIB -DVMDQUICKSURF -DVMDWITHCARBS -DVMDPOLYHEDRA -DVMDSURF -DVMDMSMS -DVMDNANOSHAPER -DVMDLATTICECUBES -DVMDTCL -DVMDTK  -DVMDSTATICPLUGINS  -DVMDGUI -DVMDFLTK 

# compiler and compiler directives 
CC          = gcc
CFLAGS      = -m64 -Wall -Wno-unknown-pragmas -O3 -ffast-math -DARCH_LINUXAMD64 $(DEFINES) $(INCDIRS) 

CCPP	    = g++
CPPFLAGS    = -m64 -Wno-deprecated -Wall -Wno-unknown-pragmas -O3 -ffast-math -std=c++11  -DARCH_LINUXAMD64 $(DEFINES) $(INCDIRS) 
CPPAVXFLAGS = -m64 -Wno-deprecated -Wall -Wno-unknown-pragmas -O3 -ffast-math -std=c++11  -mavx -DARCH_LINUXAMD64 $(DEFINES) $(INCDIRS) 
CPPAVX2FLAGS = -m64 -Wno-deprecated -Wall -Wno-unknown-pragmas -O3 -ffast-math -std=c++11  -mfma -mavx -mavx2 -DARCH_LINUXAMD64 $(DEFINES) $(INCDIRS) 
CPPAVX512FLAGS = -m64 -Wno-deprecated -Wall -Wno-unknown-pragmas -O3 -ffast-math -std=c++11  -mavx512f -DARCH_LINUXAMD64 $(DEFINES) $(INCDIRS) 
CPPAVX512ERFLAGS = -m64 -Wno-deprecated -Wall -Wno-unknown-pragmas -O3 -ffast-math -std=c++11  -mavx512f -mavx512er -DARCH_LINUXAMD64 $(DEFINES) $(INCDIRS) 
CPPNEONFLAGS = -m64 -Wno-deprecated -Wall -Wno-unknown-pragmas -O3 -ffast-math -std=c++11  -march=armv8-a+simd -DARCH_LINUXAMD64 $(DEFINES) $(INCDIRS) 
CPPSVEFLAGS = -m64 -Wno-deprecated -Wall -Wno-unknown-pragmas -O3 -ffast-math -std=c++11  -march=armv8-a+sve -DARCH_LINUXAMD64 $(DEFINES) $(INCDIRS) 

NVCC        = /usr/local/cuda-10.2/bin/nvcc
NVCCFLAGS   = -lineinfo --ptxas-options=-v -gencode arch=compute_30,code=compute_30 -gencode arch=compute_30,code=sm_35 -gencode arch=compute_30,code=sm_37 -gencode arch=compute_50,code=compute_50 -gencode arch=compute_50,code=sm_50 -gencode arch=compute_60,code=compute_60 -gencode arch=compute_60,code=sm_60 -gencode arch=compute_70,code=compute_70 -gencode arch=compute_70,code=sm_70 --ftz=true  --machine 64 -O3  -DARCH_LINUXAMD64 $(DEFINES) $(INCDIRS)

COMPILERC   = echo
RCFLAGS     = No resource compiler required on this platform.

DEPEND      = -MM
DEPENDFILE  = Makedata.depend

LOADLIBES   = $(LIBDIRS) $(LIBS) -rdynamic

LEX 	    = flex
YACC	    = yacc
YFLAGS      = -d

############################### 
# default rules 
###############################

.C.o: 
	$(ECHO) "Compiling " $< " --> " $*.o " ..."; \
	$(CCPP) $(CPPFLAGS) -c $< -o ../LINUXAMD64/$@

.C.avxo: 
	$(ECHO) "Compiling x86 AVX " $< " --> " $*.avxo " ..."; \
	$(CCPP) $(CPPAVXFLAGS) -c $< -o ../LINUXAMD64/$@

.C.avx2o: 
	$(ECHO) "Compiling x86 AVX2 " $< " --> " $*.avx2o " ..."; \
	$(CCPP) $(CPPAVX2FLAGS) -c $< -o ../LINUXAMD64/$@

.C.avx512o: 
	$(ECHO) "Compiling x86 AVX512 " $< " --> " $*.avx512o " ..."; \
	$(CCPP) $(CPPAVX512FLAGS) -c $< -o ../LINUXAMD64/$@

.C.avx512ero: 
	$(ECHO) "Compiling x86 AVX512ER " $< " --> " $*.avx512ero " ..."; \
	$(CCPP) $(CPPAVX512ERFLAGS) -c $< -o ../LINUXAMD64/$@

.C.neono: 
	$(ECHO) "Compiling ARM NEON " $< " --> " $*.neono " ..."; \
	$(CCPP) $(CPPNEONFLAGS) -c $< -o ../LINUXAMD64/$@

.C.sveo: 
	$(ECHO) "Compiling ARM SVE " $< " --> " $*.sveo " ..."; \
	$(CCPP) $(CPPSVEFLAGS) -c $< -o ../LINUXAMD64/$@

.c.o:
	$(ECHO) "Compiling " $< " --> " $*.o " ..."; \
	$(CC) $(CFLAGS) -c $< -o ../LINUXAMD64/$@

.cu.o:
	$(ECHO) "Compiling " $< " --> " $*.o " ..."; \
	$(NVCC) $(NVCCFLAGS) -c $< -o ../LINUXAMD64/$@

.cu.ptx:
	$(ECHO) "Compiling " $< " --> " $*.ptx " ..."; \
	$(NVCC) $(DEFINES) --use_fast_math -I/usr/local/encap/NVIDIA-OptiX-SDK-6.5.0-linux64/include -I/usr/local/cuda-10.2/include -gencode arch=compute_50,code=compute_50 -ptx $< -o ../LINUXAMD64/$@

.y.o:

.l.o:

########## Targets

### Source targets
all default:   vmd_LINUXAMD64

vmd_LINUXAMD64: y.tab.h $(VMD_OBJS) $(VMD_PTX)
	$(ECHO) "Linking " $@ "..."; \
	$(CD) ../LINUXAMD64 ; \
	$(CCPP) $(CPPFLAGS) -I../src -o $@ $(VMD_OBJS) $(LOADLIBES) ; 
	$(COMPILERC) $(RCFLAGS)

install:
	if [ ! -d "/usr/local/lib/vmd" ]; then \
		$(MAKEDIR) "/usr/local/lib/vmd" ; \
	fi ; \
	if [ ! -d "/usr/local/bin" ]; then \
		$(MAKEDIR) "/usr/local/bin" ; \
	fi ; \
	if [ ! -d "/usr/local/lib/vmd"/doc ]; then \
		$(MAKEDIR) "/usr/local/lib/vmd"/doc; \
	fi
	-$(COPY) ../Announcement  "/usr/local/lib/vmd"
	-$(COPY) ../README        "/usr/local/lib/vmd"
	-$(COPY) ../LICENSE       "/usr/local/lib/vmd"
	-$(COPY) ../doc/ug.pdf        "/usr/local/lib/vmd"/doc
	if [ -f /usr/local/lib/vmd/vmd_LINUXAMD64 ]; then \
           $(MOVE) "/usr/local/lib/vmd/vmd_LINUXAMD64" "/usr/local/lib/vmd/OLD_vmd_LINUXAMD64" ; $(DELETE) "/usr/local/lib/vmd/OLD_vmd_LINUXAMD64" ; fi
	-$(COPY) ../LINUXAMD64/vmd_LINUXAMD64 "/usr/local/lib/vmd"
	if [ -d "../lib/redistrib/lib_LINUXAMD64" ]; then \
		$(CD) ../lib/redistrib/lib_LINUXAMD64; $(TAR) -cf - ./* | \
		(cd "/usr/local/lib/vmd" ; $(TAR) -xf -) \
	fi ;
	-$(COPY) ../lib/stride/stride_LINUXAMD64 ../lib/surf/surf_LINUXAMD64 ../lib/tachyon/tachyon_LINUXAMD64 "/usr/local/lib/vmd"
	-$(CD) ..; $(TAR) -cf - scripts | \
	(cd "/usr/local/lib/vmd" ; $(TAR) -xf -)
	-$(CD) ../lib; $(TAR) -cf - scripts | \
	(cd "/usr/local/lib/vmd" ; $(TAR) -xf -)
	-$(CD) ..; $(TAR) -cf - python | \
	(cd "/usr/local/lib/vmd"/scripts ; $(TAR) -xf -)
	-$(CD) ..; $(TAR) -cf - plugins | \
	(cd "/usr/local/lib/vmd" ; $(TAR) -xf -)
	-$(CD) ..; $(TAR) -cf - shaders | \
	(cd "/usr/local/lib/vmd" ; $(TAR) -xf -)
	if [ -f ../LINUXAMD64/OptiXShaders.ptx ]; then \
		$(COPY) ../LINUXAMD64/OptiXShaders.ptx "/usr/local/lib/vmd/shaders"; \
	fi; 
	-$(COPY) ../data/.vmdrc ../data/.vmdsensors ../data/vmd_completion.dat "/usr/local/lib/vmd"
	$(CD) ../bin ; \
	if [ -f run_vmd_tmp ]; then $(DELETE) run_vmd_tmp; fi ; \
	if [ ! -x "/bin/csh" ]; then \
		$(ECHO) "Info: /bin/csh shell not found, installing Bourne shell startup script instead" ; \
		$(ECHO) '#!/bin/sh' >> run_vmd_tmp ; \
		$(ECHO) 'defaultvmddir="/usr/local/lib/vmd"' >> run_vmd_tmp ; \
		$(ECHO) 'vmdbasename=vmd' >> run_vmd_tmp ; \
		cat vmd.sh >> run_vmd_tmp ; \
	else \
		$(ECHO) '#!/bin/csh' >> run_vmd_tmp ; \
		$(ECHO) 'set defaultvmddir="/usr/local/lib/vmd"' >> run_vmd_tmp ; \
		$(ECHO) 'set vmdbasename=vmd' >> run_vmd_tmp ; \
		cat vmd.csh >> run_vmd_tmp ; \
	fi ; \
	chmod +x run_vmd_tmp ; \
	$(COPY) run_vmd_tmp "/usr/local/bin"/vmd ; \
	$(DELETE) run_vmd_tmp
	$(ECHO) Make sure "/usr/local/bin"/vmd is in your path.
	$(ECHO) "VMD installation complete.  Enjoy!"

##### remove most of the cruft
clean:
	$(CD) ../LINUXAMD64 ; \
		$(DELETE) *.ptx *.o *.avxo *.avx2o *.avx512o *.avx512ero *.neono *.sveo *.lst *.warnings *.depend.old core

veryclean: clean
	$(CD) ../LINUXAMD64 ; \
	  $(DELETE) vmd_LINUXAMD64
	$(CD) ../src ; \
	  $(DELETE) *.ptx *.o *.lst *.a *~ core; \
	  $(DELETE) vmd_LINUXAMD64
	$(CD) ../doc ; \
	  $(DELETE) *~ core

# The '/usr/include' stuff is to reduce checking /usr/include dates
depend: y.tab.h
	if [ "$(DEPEND)" != "" ]; then \
	echo "Building Makefile dependencies"; \
	  $(ECHO) "Creating " $(DEPENDFILE) " ..."; \
	  if [ -f $(DEPENDFILE) ]; then \
	    $(MOVE) -f $(DEPENDFILE) $(DEPENDFILE).old; \
	fi; \
	  touch $(DEPENDFILE); \
	for i in ZZZ $(VMD_CCPP) ; do \
	  if [ "$$i" != "ZZZ" ]; then \
	        $(ECHO) checking dependencies for $$i ...; \
	        $(CCPP) $(DEPEND) $(CPPFLAGS) $$i |  \
			sed -e 's/\/usr\/include\/[^ ]*\..//g' \
			    -e 's/\.\.\/lib\/.*\/[^ ]*\..//g' | \
			grep -v '^ *\\$$' >> $(DEPENDFILE) ; \
	  fi; \
	done; \
	for i in ZZZ $(VMD_CC) ; do \
	  if [ "$$i" != "ZZZ" ]; then \
	        $(ECHO) checking dependencies for $$i ...; \
	        $(CC) $(DEPEND) $(CFLAGS) $$i |  \
			sed -e 's/\/usr\/include\/[^ ]*\..//g' \
			    -e 's/\.\.\/lib\/.*\/[^ ]*\..//g' | \
			grep -v '^ *\\$$' >> $(DEPENDFILE) ; \
	  fi; \
	done; \
	$(ECHO) ParseTree.o AtomLexer.o AtomParser.o: y.tab.h \
                >> $(DEPENDFILE); \
	$(COPY) $(DEPENDFILE) $(DEPENDFILE).LINUXAMD64 ; \
	else \
	  $(ECHO) "Cannot find dependencies; your compiler does not support dependency checking."; \
        fi



# to bootstrap without a Makedata.depend file, either
#   touch Makedata.depend
# or change the following line to 'sinclude'
include Makedata.depend

